#import "VLImageEngine.h"
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <fcntl.h>
#include <unistd.h>
#include <memory>
#include <mutex>
#include <opencv2/imgproc.hpp>
#include <unordered_map>
#include <vector>
#include "../../native/src/engine.cpp"

namespace {
std::mutex mutex;
std::unordered_map<std::string, std::shared_ptr<std::atomic_bool>> jobs;
void initialize() {
  static std::once_flag once;
  std::call_once(once, [] { cv::setNumThreads(1); });
}
void setError(NSError **error, const char *description) {
  if (error)
    *error = [NSError
        errorWithDomain:@"app.velin.engine"
                   code:1
               userInfo:@{NSLocalizedDescriptionKey : [NSString stringWithUTF8String:description]}];
}
NSDictionary *info(NSString *path) {
  auto url = [NSURL fileURLWithPath:path];
  auto size = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil][NSFileSize];
  if (!size || [size unsignedLongLongValue] > 100ull * 1024 * 1024)
    throw std::invalid_argument("invalidImage");
  CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, nullptr);
  if (!source) throw std::invalid_argument("invalidImage");
  NSDictionary *properties =
      CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, nullptr));
  CFRelease(source);
  NSInteger width = [properties[(id)kCGImagePropertyPixelWidth] integerValue];
  NSInteger height = [properties[(id)kCGImagePropertyPixelHeight] integerValue];
  NSInteger orientation = [properties[(id)kCGImagePropertyOrientation] integerValue];
  if (width < 2 || height < 2 || (std::int64_t)width * height > 100000000)
    throw std::invalid_argument("invalidImage");
  if (orientation >= 5 && orientation <= 8) std::swap(width, height);
  return @{@"path" : path, @"width" : @(width), @"height" : @(height)};
}
cv::Mat decode(NSString *path, std::int64_t pixels, int maxEdge = 32768) {
  auto metadata = info(path);
  const double w = [metadata[@"width"] doubleValue], h = [metadata[@"height"] doubleValue];
  const double factor =
      std::min(1., std::min(std::sqrt(pixels / (w * h)), maxEdge / std::max(w, h)));
  auto url = [NSURL fileURLWithPath:path];
  CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, nullptr);
  if (!source) throw std::invalid_argument("invalidImage");
  NSDictionary *options = @{
    (id)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
    (id)kCGImageSourceCreateThumbnailWithTransform : @YES,
    (id)kCGImageSourceThumbnailMaxPixelSize : @(std::max(2., std::floor(std::max(w, h) * factor))),
    (id)kCGImageSourceShouldCacheImmediately : @YES
  };
  CGImageRef image =
      CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
  CFRelease(source);
  if (!image) throw std::invalid_argument("invalidImage");
  cv::Mat rgba((int)CGImageGetHeight(image), (int)CGImageGetWidth(image), CV_8UC4);
  CGColorSpaceRef color = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  CGContextRef context =
      CGBitmapContextCreate(rgba.data, rgba.cols, rgba.rows, 8, rgba.step, color,
                            kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
  CGColorSpaceRelease(color);
  if (!context) {
    CGImageRelease(image);
    throw std::runtime_error("resourceLimit");
  }
  // Composite transparent gallery images onto paper white before RGB processing.
  CGContextSetRGBFillColor(context, 1, 1, 1, 1);
  CGContextFillRect(context, CGRectMake(0, 0, rgba.cols, rgba.rows));
  CGContextDrawImage(context, CGRectMake(0, 0, rgba.cols, rgba.rows), image);
  CGContextRelease(context);
  CGImageRelease(image);
  return rgba;
}
NSDictionary *detection(const std::optional<velin::Detection> &found) {
  if (!found) return nil;
  NSMutableArray *corners = [NSMutableArray arrayWithCapacity:8];
  for (const auto &p : found->quad) {
    [corners addObject:@(p.x)];
    [corners addObject:@(p.y)];
  }
  return @{@"corners" : corners, @"score" : @(found->score)};
}
void releaseData(void *, const void *data, size_t) { free(const_cast<void *>(data)); }
}  // namespace

@implementation VLImageEngine
+ (NSDictionary *)inspect:(NSString *)path error:(NSError **)error {
  try {
    return info(path);
  } catch (const std::exception &e) {
    setError(error, e.what());
    return nil;
  }
}
+ (NSDictionary *)detect:(NSString *)path error:(NSError **)error {
  try {
    initialize();
    auto rgba = decode(path, 960 * 960, 960);
    return detection(velin::detect(rgba));
  } catch (const std::exception &e) {
    setError(error, e.what());
    return nil;
  }
}
+ (NSDictionary *)detectBuffer:(CVPixelBufferRef)buffer {
  initialize();
  if (CVPixelBufferGetPlaneCount(buffer) < 1) return nil;
  if (CVPixelBufferLockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess)
    return nil;
  NSDictionary *result = nil;
  try {
    cv::Mat gray((int)CVPixelBufferGetHeightOfPlane(buffer, 0),
                 (int)CVPixelBufferGetWidthOfPlane(buffer, 0), CV_8UC1,
                 CVPixelBufferGetBaseAddressOfPlane(buffer, 0),
                 CVPixelBufferGetBytesPerRowOfPlane(buffer, 0));
    result = detection(velin::detect(gray));
  } catch (const std::exception &) {
    result = nil;
  }
  CVPixelBufferUnlockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly);
  return result;
}
+ (BOOL)createJob:(NSString *)job error:(NSError **)error {
  try {
    std::lock_guard<std::mutex> lock(mutex);
    if (!jobs.emplace(job.UTF8String, std::make_shared<std::atomic_bool>(false)).second)
      throw std::runtime_error("resourceLimit");
    return YES;
  } catch (const std::exception &e) {
    setError(error, e.what());
    return NO;
  }
}
+ (BOOL)cancelJob:(NSString *)job error:(NSError **)error {
  try {
    std::lock_guard<std::mutex> lock(mutex);
    auto found = jobs.find(job.UTF8String);
    if (found != jobs.end()) found->second->store(true);
    return YES;
  } catch (const std::exception &e) {
    setError(error, e.what());
    return NO;
  }
}
+ (BOOL)releaseJob:(NSString *)job error:(NSError **)error {
  try {
    std::lock_guard<std::mutex> lock(mutex);
    jobs.erase(job.UTF8String);
    return YES;
  } catch (const std::exception &e) {
    setError(error, e.what());
    return NO;
  }
}
+ (NSDictionary *)render:(NSString *)source
             destination:(NSString *)destination
                 corners:(NSArray<NSNumber *> *)corners
                rotation:(NSInteger)rotation
                  preset:(NSInteger)preset
                  shadow:(double)shadow
                   scale:(double)scale
                 quality:(NSInteger)quality
               maxPixels:(NSInteger)maxPixels
                     job:(NSString *)job
                   error:(NSError **)error {
  NSString *temporary = [destination stringByAppendingString:@".part"];
  try {
    initialize();
    if (corners.count != 8 || quality < 70 || quality > 100)
      throw std::invalid_argument("invalidImage");
    if ([[NSFileManager defaultManager] fileExistsAtPath:destination])
      throw std::runtime_error("storage");
    auto rgba = decode(source, 24000000);
    velin::Recipe recipe;
    for (int i = 0; i < 4; ++i)
      recipe.quad[i] = {[corners[i * 2] doubleValue], [corners[i * 2 + 1] doubleValue]};
    recipe.quarter_turns = (int)rotation;
    recipe.preset = static_cast<velin::Preset>(preset);
    recipe.shadow_strength = shadow;
    std::shared_ptr<std::atomic_bool> cancelled;
    {
      std::lock_guard<std::mutex> lock(mutex);
      cancelled = jobs.at(job.UTF8String);
    }
    auto rgb = velin::render(rgba, recipe, {scale, maxPixels}, cancelled.get());
    rgba.release();
    const size_t count = rgb.total() * 3;
    void *bytes = malloc(count);
    if (!bytes) throw std::bad_alloc();
    memcpy(bytes, rgb.data, count);
    CGDataProviderRef provider = CGDataProviderCreateWithData(nullptr, bytes, count, releaseData);
    CGColorSpaceRef color = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGImageRef image =
        CGImageCreate(rgb.cols, rgb.rows, 8, 24, rgb.cols * 3, color, kCGImageAlphaNone, provider,
                      nullptr, false, kCGRenderingIntentRelativeColorimetric);
    CGColorSpaceRelease(color);
    CGDataProviderRelease(provider);
    if (!image) throw std::runtime_error("processing");
    auto url = [NSURL fileURLWithPath:temporary];
    CGImageDestinationRef output =
        CGImageDestinationCreateWithURL((__bridge CFURLRef)url, CFSTR("public.jpeg"), 1, nullptr);
    if (!output) {
      CGImageRelease(image);
      throw std::runtime_error("storage");
    }
    CGImageDestinationAddImage(output, image, (__bridge CFDictionaryRef) @{
      (id)kCGImageDestinationLossyCompressionQuality : @(quality / 100.)
    });
    const bool success = CGImageDestinationFinalize(output);
    CFRelease(output);
    CGImageRelease(image);
    if (!success) throw std::runtime_error("storage");
    const int descriptor = open(temporary.fileSystemRepresentation, O_WRONLY);
    if (descriptor < 0) throw std::runtime_error("storage");
    const bool flushed = fsync(descriptor) == 0;
    close(descriptor);
    if (!flushed) throw std::runtime_error("storage");
    if (![[NSFileManager defaultManager] moveItemAtPath:temporary toPath:destination error:error])
      return nil;
    return @{@"path" : destination, @"width" : @(rgb.cols), @"height" : @(rgb.rows)};
  } catch (const std::exception &e) {
    [[NSFileManager defaultManager] removeItemAtPath:temporary error:nil];
    setError(error, e.what());
    return nil;
  }
}
@end
