#pragma once

#include <array>
#include <atomic>
#include <cstdint>
#include <opencv2/core.hpp>
#include <optional>
#include <stdexcept>

namespace velin {
constexpr int engine_version = 1;
constexpr std::int64_t max_render_pixels = 24000000;
struct Point {
  double x;
  double y;
};
using Quad = std::array<Point, 4>;
enum class Preset { original, natural, clean, grayscale, black_and_white };
struct Detection {
  Quad quad;
  double score;
};
struct Recipe {
  Quad quad{{{0, 0}, {1, 0}, {1, 1}, {0, 1}}};
  int quarter_turns = 0;
  Preset preset = Preset::natural;
  double shadow_strength = 0;
};
struct RenderOptions {
  double scale = 1;
  std::int64_t pixel_limit = max_render_pixels;
};
class Cancelled : public std::runtime_error {
 public:
  Cancelled() : std::runtime_error("cancelled") {}
};
bool valid_quad(const Quad& quad) noexcept;
cv::Size rectified_size(const Quad& quad, cv::Size source);
// Luminance is the live fast path; RGB/RGBA adds chromatic edges on stills.
std::optional<Detection> detect(const cv::Mat& image);
// Input is borrowed upright premultiplied RGBA; output is owned RGB on white.
cv::Mat render(const cv::Mat& rgba, const Recipe& recipe, RenderOptions options = {},
               const std::atomic_bool* cancelled = nullptr);
}  // namespace velin
