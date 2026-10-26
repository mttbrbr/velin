#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface VLImageEngine : NSObject
+ (nullable NSDictionary *)inspect:(NSString *)path error:(NSError *_Nullable *_Nullable)error;
+ (nullable NSDictionary *)detect:(NSString *)path error:(NSError *_Nullable *_Nullable)error;
+ (nullable NSDictionary *)detectBuffer:(CVPixelBufferRef)buffer;
+ (BOOL)createJob:(NSString *)job error:(NSError *_Nullable *_Nullable)error;
+ (BOOL)cancelJob:(NSString *)job error:(NSError *_Nullable *_Nullable)error;
+ (BOOL)releaseJob:(NSString *)job error:(NSError *_Nullable *_Nullable)error;
+ (nullable NSDictionary *)render:(NSString *)source
                      destination:(NSString *)destination
                          corners:(NSArray<NSNumber *> *)corners
                         rotation:(NSInteger)rotation
                           preset:(NSInteger)preset
                           shadow:(double)shadow
                            scale:(double)scale
                          quality:(NSInteger)quality
                        maxPixels:(NSInteger)maxPixels
                              job:(NSString *)job
                            error:(NSError *_Nullable *_Nullable)error;
@end
NS_ASSUME_NONNULL_END
