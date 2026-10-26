#include "velin/engine.hpp"

#include <cmath>
#include <iostream>
#include <limits>
#include <opencv2/imgproc.hpp>

namespace {
void require(bool condition, const char* message) {
  if (!condition) throw std::runtime_error(message);
}
template <class F>
void rejects(F f, const char* message) {
  bool rejected = false;
  try {
    f();
  } catch (const std::invalid_argument&) {
    rejected = true;
  }
  require(rejected, message);
}
}  // namespace
int main() {
  try {
    velin::Recipe recipe;
    require(velin::valid_quad(recipe.quad), "full quad must be valid");
    auto bow = recipe.quad;
    std::swap(bow[1], bow[2]);
    require(!velin::valid_quad(bow), "crossed corners must be rejected");
    auto invalid = recipe.quad;
    invalid[0].x = std::numeric_limits<double>::quiet_NaN();
    require(!velin::valid_quad(invalid), "NaN must be rejected");
    cv::Mat source(300, 200, CV_8UC4, cv::Scalar(30, 90, 180, 255));
    cv::rectangle(source, {20, 25}, {180, 275}, {230, 235, 240, 255}, -1);
    cv::line(source, {40, 70}, {150, 70}, {20, 20, 20, 255}, 1);
    const auto original = source.clone();
    recipe.preset = velin::Preset::original;
    auto output = velin::render(source, recipe);
    require(output.cols == 200 && output.rows == 300, "full quad preserves size");
    require(output.at<cv::Vec3b>(0, 0) == cv::Vec3b(30, 90, 180), "RGB channel order");
    require(cv::norm(source, original, cv::NORM_INF) == 0, "source must stay immutable");
    cv::Mat transparent(20, 30, CV_8UC4, cv::Scalar(0, 0, 0, 0));
    require(velin::render(transparent, recipe).at<cv::Vec3b>(0, 0) == cv::Vec3b(255, 255, 255),
            "transparent images composite onto white paper");
    cv::Mat thin(2, 100, CV_8UC4, cv::Scalar(255, 255, 255, 255));
    auto tiny = velin::render(thin, recipe, {1, 4});
    require(tiny.total() <= 4, "pixel budget remains bounded with minimum dimensions");
    recipe.quarter_turns = 1;
    output = velin::render(source, recipe);
    require(output.cols == 300 && output.rows == 200, "quarter turn dimensions");
    output = velin::render(source, recipe, {.5, 24000000});
    require(output.cols == 150 && output.rows == 100, "scaled rotated dimensions");
    recipe.quarter_turns = 0;
    for (int preset = 0; preset < 5; ++preset) {
      recipe.preset = static_cast<velin::Preset>(preset);
      recipe.shadow_strength = .3;
      output = velin::render(source, recipe);
      require(output.type() == CV_8UC3, "all outputs are RGB");
      if (preset >= 3) {
        const auto p = output.at<cv::Vec3b>(100, 100);
        require(p[0] == p[1] && p[1] == p[2], "gray channels agree");
      }
    }
    std::atomic_bool cancelled{true};
    bool stopped = false;
    try {
      velin::render(source, recipe, {}, &cancelled);
    } catch (const velin::Cancelled&) {
      stopped = true;
    }
    require(stopped, "cancellation must be observed");
    rejects([&] { velin::render(source, recipe, {2, 24000000}); }, "upscale rejected");
    recipe.shadow_strength = -1;
    rejects([&] { velin::render(source, recipe); }, "negative shadow rejected");
    cv::Mat blank(600, 800, CV_8UC1, cv::Scalar(50));
    require(!velin::detect(blank), "blank background must not detect a page");
    cv::Mat low_contrast(600, 800, CV_8UC1, cv::Scalar(190));
    cv::rectangle(low_contrast, {160, 80}, {640, 520}, cv::Scalar(202), -1);
    require(velin::detect(low_contrast).has_value(), "low contrast paper remains detectable");
    cv::Mat chromatic(600, 800, CV_8UC4, cv::Scalar(180, 180, 180, 255));
    cv::rectangle(chromatic, {160, 80}, {640, 520}, cv::Scalar(150, 180, 255, 255), -1);
    cv::Mat luminance;
    cv::cvtColor(chromatic, luminance, cv::COLOR_RGBA2GRAY);
    require(!velin::detect(luminance), "isoluminant fixture has no grayscale edge");
    const auto chromatic_detection = velin::detect(chromatic);
    require(chromatic_detection.has_value(), "RGB preserves isoluminant document edges");
    require(chromatic_detection->score < .8, "chromatic-only proposals require review");
    const std::vector<cv::Point> corners{{160, 70}, {670, 110}, {630, 530}, {100, 480}};
    cv::fillConvexPoly(blank, corners, cv::Scalar(235));
    const auto detection = velin::detect(blank);
    require(detection.has_value(), "synthetic perspective page detected");
    require(velin::valid_quad(detection->quad), "detected corners are valid");
    for (int i = 0; i < 4; ++i) {
      require(std::abs(detection->quad[i].x - corners[i].x / 799.) < .02 &&
                  std::abs(detection->quad[i].y - corners[i].y / 599.) < .02,
              "perspective corners stay close to fixture");
    }
    cv::Mat padded(320, 230, CV_8UC4, cv::Scalar(0));
    auto roi = padded(cv::Rect(10, 10, 200, 300));
    source.copyTo(roi);
    recipe = {};
    recipe.preset = velin::Preset::original;
    require(cv::norm(velin::render(roi, recipe), velin::render(source, recipe), cv::NORM_INF) == 0,
            "non-contiguous row stride supported");
    std::cout << "Velin geometry, detection, filters, stride and cancellation passed\n";
    return 0;
  } catch (const std::exception& error) {
    std::cerr << error.what() << '\n';
    return 1;
  }
}
