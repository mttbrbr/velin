#include <algorithm>
#include <chrono>
#include <cmath>
#include <iostream>
#include <opencv2/imgproc.hpp>
#include <vector>

#include "velin/engine.hpp"

namespace {
using Clock = std::chrono::steady_clock;
template <class F>
std::vector<double> measure(int count, F operation) {
  for (int i = 0; i < 2; ++i) operation();
  std::vector<double> samples;
  for (int i = 0; i < count; ++i) {
    const auto start = Clock::now();
    operation();
    samples.push_back(std::chrono::duration<double, std::milli>(Clock::now() - start).count());
  }
  std::sort(samples.begin(), samples.end());
  return samples;
}
double percentile(const std::vector<double>& values, double q) {
  return values[std::min(values.size() - 1, size_t(std::ceil(q * values.size()) - 1))];
}
}  // namespace
int main() {
  cv::setNumThreads(1);
  cv::Mat frame(720, 960, CV_8UC1, cv::Scalar(40));
  cv::fillConvexPoly(frame, std::vector<cv::Point>{{180, 60}, {820, 100}, {790, 650}, {120, 590}},
                     cv::Scalar(235));
  auto detection = measure(100, [&] {
    if (!velin::detect(frame)) throw std::runtime_error("fixture not detected");
  });
  cv::Mat source(4000, 3000, CV_8UC4, cv::Scalar(230, 233, 235, 255));
  for (int y = 120; y < 3900; y += 40) cv::line(source, {120, y}, {2800, y}, {30, 30, 30, 255}, 2);
  velin::Recipe recipe;
  auto rendering = measure(10, [&] { auto result = velin::render(source, recipe); });
  std::cout << "{\"scope\":\"synthetic desktop only; not mobile acceptance\","
            << "\"engine_version\":" << velin::engine_version << ","
            << "\"opencv\":\"4.14.0\",\"threads\":1,"
            << "\"detection\":{\"width\":960,\"height\":720,\"samples\":100,\"p50_ms\":"
            << percentile(detection, .5) << ",\"p95_ms\":" << percentile(detection, .95) << "},"
            << "\"render\":{\"input_pixels\":12000000,\"samples\":10,\"p50_ms\":"
            << percentile(rendering, .5) << ",\"p95_ms\":" << percentile(rendering, .95) << "}}\n";
}
