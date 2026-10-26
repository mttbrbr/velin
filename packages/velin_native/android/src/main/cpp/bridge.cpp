#include <android/bitmap.h>
#include <jni.h>

#include <memory>
#include <mutex>
#include <opencv2/imgproc.hpp>
#include <string>
#include <unordered_map>

#include "velin/engine.hpp"

namespace {
std::mutex jobs_mutex;
std::unordered_map<std::string, std::shared_ptr<std::atomic_bool>> jobs;
std::string text(JNIEnv* env, jstring value) {
  const char* chars = env->GetStringUTFChars(value, nullptr);
  if (!chars) throw std::runtime_error("invalid job id");
  std::string result(chars);
  env->ReleaseStringUTFChars(value, chars);
  return result;
}
void fail(JNIEnv* env, const char* message) {
  env->ThrowNew(env->FindClass("java/lang/IllegalStateException"), message);
}
class LockedBitmap {
 public:
  LockedBitmap(JNIEnv* env, jobject bitmap) : env_(env), bitmap_(bitmap) {
    if (AndroidBitmap_getInfo(env, bitmap, &info_) != ANDROID_BITMAP_RESULT_SUCCESS ||
        info_.format != ANDROID_BITMAP_FORMAT_RGBA_8888)
      throw std::invalid_argument("expected RGBA bitmap");
    if (AndroidBitmap_lockPixels(env, bitmap, &data_) != ANDROID_BITMAP_RESULT_SUCCESS)
      throw std::runtime_error("bitmap lock failed");
  }
  ~LockedBitmap() {
    if (data_) AndroidBitmap_unlockPixels(env_, bitmap_);
  }
  cv::Mat mat() const {
    return {int(info_.height), int(info_.width), CV_8UC4, data_, info_.stride};
  }

 private:
  JNIEnv* env_;
  jobject bitmap_;
  AndroidBitmapInfo info_{};
  void* data_ = nullptr;
};
jdoubleArray detection(JNIEnv* env, const std::optional<velin::Detection>& found) {
  if (!found) return nullptr;
  double values[9];
  for (int i = 0; i < 4; ++i) {
    values[i * 2] = found->quad[i].x;
    values[i * 2 + 1] = found->quad[i].y;
  }
  values[8] = found->score;
  auto result = env->NewDoubleArray(9);
  if (result) env->SetDoubleArrayRegion(result, 0, 9, values);
  return result;
}
}  // namespace
extern "C" JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM*, void*) {
  cv::setNumThreads(1);
  return JNI_VERSION_1_6;
}
extern "C" JNIEXPORT jdoubleArray JNICALL
Java_app_velin_nativebridge_NativeEngine_detectBitmap(JNIEnv* env, jobject, jobject bitmap) {
  try {
    LockedBitmap input(env, bitmap);
    return detection(env, velin::detect(input.mat()));
  } catch (const std::exception& e) {
    fail(env, e.what());
    return nullptr;
  }
}
extern "C" JNIEXPORT jdoubleArray JNICALL Java_app_velin_nativebridge_NativeEngine_detectLuma(
    JNIEnv* env, jobject, jobject buffer, jint width, jint height, jint stride, jint left, jint top,
    jint crop_width, jint crop_height, jint rotation) {
  try {
    auto* data = env->GetDirectBufferAddress(buffer);
    auto capacity = env->GetDirectBufferCapacity(buffer);
    if (!data || width < 2 || height < 2 || stride < width ||
        capacity < std::int64_t(stride) * (height - 1) + width || left < 0 || top < 0 ||
        crop_width < 2 || crop_height < 2 || left + crop_width > width ||
        top + crop_height > height)
      throw std::invalid_argument("invalid luminance buffer");
    cv::Mat gray(height, width, CV_8UC1, data, stride);
    auto cropped = gray(cv::Rect(left, top, crop_width, crop_height));
    cv::Mat upright = cropped;
    if (rotation == 90)
      cv::rotate(cropped, upright, cv::ROTATE_90_CLOCKWISE);
    else if (rotation == 180)
      cv::rotate(cropped, upright, cv::ROTATE_180);
    else if (rotation == 270)
      cv::rotate(cropped, upright, cv::ROTATE_90_COUNTERCLOCKWISE);
    else if (rotation != 0)
      throw std::invalid_argument("invalid rotation");
    return detection(env, velin::detect(upright));
  } catch (const std::exception& e) {
    fail(env, e.what());
    return nullptr;
  }
}
extern "C" JNIEXPORT void JNICALL Java_app_velin_nativebridge_NativeEngine_createJob(JNIEnv* env,
                                                                                     jobject,
                                                                                     jstring id) {
  try {
    std::lock_guard<std::mutex> lock(jobs_mutex);
    const auto key = text(env, id);
    if (jobs.count(key)) throw std::invalid_argument("duplicate job");
    jobs[key] = std::make_shared<std::atomic_bool>(false);
  } catch (const std::exception& e) {
    fail(env, e.what());
  }
}
extern "C" JNIEXPORT void JNICALL Java_app_velin_nativebridge_NativeEngine_cancelJob(JNIEnv* env,
                                                                                     jobject,
                                                                                     jstring id) {
  try {
    std::lock_guard<std::mutex> lock(jobs_mutex);
    auto found = jobs.find(text(env, id));
    if (found != jobs.end()) found->second->store(true);
  } catch (const std::exception& e) {
    fail(env, e.what());
  }
}
extern "C" JNIEXPORT void JNICALL Java_app_velin_nativebridge_NativeEngine_releaseJob(JNIEnv* env,
                                                                                      jobject,
                                                                                      jstring id) {
  try {
    std::lock_guard<std::mutex> lock(jobs_mutex);
    jobs.erase(text(env, id));
  } catch (const std::exception& e) {
    fail(env, e.what());
  }
}
extern "C" JNIEXPORT jobject JNICALL Java_app_velin_nativebridge_NativeEngine_render(
    JNIEnv* env, jobject, jobject bitmap, jdoubleArray corners, jint rotation, jint preset,
    jdouble shadow, jdouble scale, jlong max_pixels, jstring job) {
  try {
    if (env->GetArrayLength(corners) != 8) throw std::invalid_argument("invalid corners");
    double points[8];
    env->GetDoubleArrayRegion(corners, 0, 8, points);
    velin::Recipe recipe;
    for (int i = 0; i < 4; ++i) recipe.quad[i] = {points[i * 2], points[i * 2 + 1]};
    recipe.quarter_turns = rotation;
    recipe.preset = static_cast<velin::Preset>(preset);
    recipe.shadow_strength = shadow;
    std::shared_ptr<std::atomic_bool> cancelled;
    {
      std::lock_guard<std::mutex> lock(jobs_mutex);
      cancelled = jobs.at(text(env, job));
    }
    LockedBitmap input(env, bitmap);
    auto rgb = velin::render(input.mat(), recipe, {scale, max_pixels}, cancelled.get());
    auto bitmap_class = env->FindClass("android/graphics/Bitmap");
    auto config_class = env->FindClass("android/graphics/Bitmap$Config");
    auto config = env->GetStaticObjectField(
        config_class,
        env->GetStaticFieldID(config_class, "ARGB_8888", "Landroid/graphics/Bitmap$Config;"));
    auto create =
        env->GetStaticMethodID(bitmap_class, "createBitmap",
                               "(IILandroid/graphics/Bitmap$Config;)Landroid/graphics/Bitmap;");
    auto output = env->CallStaticObjectMethod(bitmap_class, create, rgb.cols, rgb.rows, config);
    if (env->ExceptionCheck() || !output) return nullptr;
    LockedBitmap target(env, output);
    auto target_mat = target.mat();
    cv::cvtColor(rgb, target_mat, cv::COLOR_RGB2RGBA);
    return output;
  } catch (const std::exception& e) {
    fail(env, e.what());
    return nullptr;
  }
}
