#include "velin/engine.hpp"

#include <algorithm>
#include <cmath>
#include <limits>
#include <opencv2/imgproc.hpp>
#include <vector>

namespace velin {
namespace {
double cross(Point a, Point b, Point c) {
  return (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
}
double distance(Point a, Point b, cv::Size size) {
  return std::hypot((a.x - b.x) * (size.width - 1), (a.y - b.y) * (size.height - 1));
}
void check_cancelled(const std::atomic_bool* flag) {
  if (flag && flag->load(std::memory_order_relaxed)) throw Cancelled();
}
Quad normalized_quad(std::vector<cv::Point> points, cv::Size size) {
  cv::Point2d center;
  for (const auto& p : points) center += cv::Point2d(p);
  center *= .25;
  std::sort(points.begin(), points.end(), [&](auto a, auto b) {
    return std::atan2(a.y - center.y, a.x - center.x) < std::atan2(b.y - center.y, b.x - center.x);
  });
  auto first = std::min_element(points.begin(), points.end(),
                                [](auto a, auto b) { return a.x + a.y < b.x + b.y; });
  std::rotate(points.begin(), first, points.end());
  Quad result;
  for (int i = 0; i < 4; ++i) {
    result[i] = {points[i].x / double(size.width - 1), points[i].y / double(size.height - 1)};
  }
  return result;
}
void normalize_shadows(cv::Mat& rgb, double strength) {
  if (strength <= 0) return;
  cv::Mat gray, small, light;
  cv::cvtColor(rgb, gray, cv::COLOR_RGB2GRAY);
  const double down = std::min(1., 384. / std::max(rgb.cols, rgb.rows));
  cv::resize(gray, small, {}, down, down, cv::INTER_AREA);
  cv::morphologyEx(small, small, cv::MORPH_CLOSE,
                   cv::getStructuringElement(cv::MORPH_ELLIPSE, {21, 21}));
  cv::GaussianBlur(small, small, {0, 0}, 9);
  cv::resize(small, light, rgb.size(), 0, 0, cv::INTER_LINEAR);
  for (int y = 0; y < rgb.rows; ++y) {
    auto* row = rgb.ptr<cv::Vec3b>(y);
    const auto* illumination = light.ptr<std::uint8_t>(y);
    for (int x = 0; x < rgb.cols; ++x) {
      const double gain =
          1 +
          strength * (std::clamp(235. / std::max(illumination[x], std::uint8_t{48}), 1., 1.8) - 1);
      for (int c = 0; c < 3; ++c) row[x][c] = cv::saturate_cast<std::uint8_t>(row[x][c] * gain);
    }
  }
}
void natural_color(cv::Mat& rgb) {
  cv::Vec3d sum(0, 0, 0);
  std::int64_t count = 0;
  // Estimate only from bright, nearly neutral paper; cap channel corrections.
  for (int y = 0; y < rgb.rows; y += 4) {
    const auto* row = rgb.ptr<cv::Vec3b>(y);
    for (int x = 0; x < rgb.cols; x += 4) {
      const auto p = row[x];
      const int lo = std::min({p[0], p[1], p[2]}), hi = std::max({p[0], p[1], p[2]});
      if (lo > 100 && hi < 245 && hi - lo < 40) {
        sum += cv::Vec3d(p[0], p[1], p[2]);
        ++count;
      }
    }
  }
  if (count < std::max<std::int64_t>(4, rgb.total() / 800)) return;
  const double neutral = (sum[0] + sum[1] + sum[2]) / 3;
  cv::Vec3d gains;
  for (int c = 0; c < 3; ++c) gains[c] = std::clamp(neutral / sum[c], .97, 1.03);
  for (int y = 0; y < rgb.rows; ++y) {
    auto* row = rgb.ptr<cv::Vec3b>(y);
    for (int x = 0; x < rgb.cols; ++x)
      for (int c = 0; c < 3; ++c) row[x][c] = cv::saturate_cast<std::uint8_t>(row[x][c] * gains[c]);
  }
}
}  // namespace

bool valid_quad(const Quad& p) noexcept {
  double area = 0;
  for (int i = 0; i < 4; ++i) {
    const auto a = p[i], b = p[(i + 1) % 4], c = p[(i + 2) % 4];
    if (!std::isfinite(a.x) || !std::isfinite(a.y) || a.x < 0 || a.x > 1 || a.y < 0 || a.y > 1 ||
        cross(a, b, c) <= 1e-8)
      return false;
    area += a.x * b.y - b.x * a.y;
  }
  return area * .5 >= .0025;
}

cv::Size rectified_size(const Quad& quad, cv::Size source) {
  if (!valid_quad(quad) || source.width < 2 || source.height < 2)
    throw std::invalid_argument("invalid geometry");
  const auto width =
      std::max(distance(quad[0], quad[1], source), distance(quad[3], quad[2], source));
  const auto height =
      std::max(distance(quad[0], quad[3], source), distance(quad[1], quad[2], source));
  return {std::max(2, int(std::lround(width)) + 1), std::max(2, int(std::lround(height)) + 1)};
}

std::optional<Detection> detect(const cv::Mat& image) {
  if (image.empty() ||
      (image.type() != CV_8UC1 && image.type() != CV_8UC3 && image.type() != CV_8UC4) ||
      image.cols < 16 || image.rows < 16)
    return std::nullopt;
  cv::Mat reduced, gray, blurred, edges;
  const double factor = std::min(1., 960. / std::max(image.cols, image.rows));
  cv::resize(image, reduced, {}, factor, factor, cv::INTER_AREA);
  if (reduced.channels() == 4) cv::cvtColor(reduced, reduced, cv::COLOR_RGBA2RGB);
  if (reduced.channels() == 3)
    cv::cvtColor(reduced, gray, cv::COLOR_RGB2GRAY);
  else
    gray = reduced;
  cv::GaussianBlur(gray, blurred, {5, 5}, 1);
  std::optional<Detection> best;
  const auto consider = [&](cv::Mat mask) {
    cv::morphologyEx(mask, mask, cv::MORPH_CLOSE,
                     cv::getStructuringElement(cv::MORPH_RECT, {5, 5}));
    std::vector<std::vector<cv::Point>> contours;
    cv::findContours(mask, contours, cv::RETR_LIST, cv::CHAIN_APPROX_SIMPLE);
    for (const auto& contour : contours) {
      const double perimeter = cv::arcLength(contour, true);
      if (perimeter < 60) continue;
      std::vector<cv::Point> polygon;
      cv::approxPolyDP(contour, polygon, perimeter * .02, true);
      if (polygon.size() != 4 || !cv::isContourConvex(polygon)) continue;
      const double coverage = std::abs(cv::contourArea(polygon)) / reduced.total();
      if (coverage < .06 || coverage > .985) continue;
      auto quad = normalized_quad(polygon, reduced.size());
      if (!valid_quad(quad)) continue;
      double worst_cosine = 0;
      for (int i = 0; i < 4; ++i) {
        auto a = polygon[i] - polygon[(i + 3) % 4];
        auto b = polygon[(i + 1) % 4] - polygon[i];
        const double denominator = cv::norm(a) * cv::norm(b);
        if (denominator < 1) {
          worst_cosine = 1;
          break;
        }
        worst_cosine = std::max(worst_cosine, std::abs(a.dot(b) / denominator));
      }
      if (worst_cosine > .92) continue;
      const double score =
          std::clamp(.4 + .35 * std::sqrt(coverage) + .25 * (1 - worst_cosine), 0., 1.);
      if (!best || score > best->score) best = Detection{quad, score};
    }
  };
  for (const int threshold : {6, 16, 35, 70}) {
    cv::Canny(blurred, edges, threshold, threshold * 3);
    consider(edges);
  }
  if (!best) {
    // Detection-only local contrast; the source and exported image are untouched.
    cv::Mat enhanced;
    cv::createCLAHE(2., {8, 8})->apply(gray, enhanced);
    cv::GaussianBlur(enhanced, enhanced, {5, 5}, 1);
    cv::Canny(enhanced, edges, 6, 18);
    consider(edges);
  }
  if (reduced.channels() == 3 && !best) {
    // Equal-luminance paper/background boundaries disappear in grayscale.
    // Preserve their chromatic evidence for still images without changing pixels.
    std::vector<cv::Mat> channels;
    cv::split(reduced, channels);
    cv::Mat combined = cv::Mat::zeros(gray.size(), CV_8UC1);
    for (auto& channel : channels) {
      cv::GaussianBlur(channel, channel, {5, 5}, 1);
      cv::Canny(channel, edges, 6, 18);
      cv::bitwise_or(combined, edges, combined);
    }
    consider(combined);
    // Chromatic-only proposals remain explicitly reviewable until calibrated.
    if (best) best->score = std::min(best->score, .79);
  }
  return best;
}

cv::Mat render(const cv::Mat& rgba, const Recipe& recipe, RenderOptions options,
               const std::atomic_bool* cancelled) {
  if (rgba.empty() || rgba.type() != CV_8UC4 || !valid_quad(recipe.quad) ||
      recipe.quarter_turns < 0 || recipe.quarter_turns > 3 ||
      !std::isfinite(recipe.shadow_strength) || recipe.shadow_strength < 0 ||
      recipe.shadow_strength > 1 || !std::isfinite(options.scale) || options.scale <= 0 ||
      options.scale > 1 || options.pixel_limit < 4 || options.pixel_limit > max_render_pixels ||
      int(recipe.preset) < 0 || int(recipe.preset) > 4)
    throw std::invalid_argument("invalid render request");
  check_cancelled(cancelled);
  auto full = rectified_size(recipe.quad, rgba.size());
  const double scale = std::min(
      options.scale, std::min(std::sqrt(options.pixel_limit / (double(full.width) * full.height)),
                              32768. / std::max(full.width, full.height)));
  cv::Size output(std::max(2, int(std::floor(full.width * scale))),
                  std::max(2, int(std::floor(full.height * scale))));
  if (std::int64_t(output.width) * output.height > options.pixel_limit) {
    if (output.width >= output.height)
      output.width = int(options.pixel_limit / output.height);
    else
      output.height = int(options.pixel_limit / output.width);
  }
  std::array<cv::Point2f, 4> src, dst{{{0, 0},
                                       {float(output.width - 1), 0},
                                       {float(output.width - 1), float(output.height - 1)},
                                       {0, float(output.height - 1)}}};
  for (int i = 0; i < 4; ++i)
    src[i] = {float(recipe.quad[i].x * (rgba.cols - 1)), float(recipe.quad[i].y * (rgba.rows - 1))};
  cv::Mat rgb, warped;
  cv::cvtColor(rgba, rgb, cv::COLOR_RGBA2RGB);
  // Platform decoders supply premultiplied RGBA. Composite alpha on white paper.
  for (int y = 0; y < rgba.rows; ++y) {
    const auto* input = rgba.ptr<cv::Vec4b>(y);
    auto* target = rgb.ptr<cv::Vec3b>(y);
    for (int x = 0; x < rgba.cols; ++x) {
      const int white = 255 - input[x][3];
      if (white)
        for (int c = 0; c < 3; ++c)
          target[x][c] = cv::saturate_cast<std::uint8_t>(target[x][c] + white);
    }
  }
  cv::warpPerspective(rgb, warped, cv::getPerspectiveTransform(src.data(), dst.data()), output,
                      cv::INTER_LINEAR, cv::BORDER_REPLICATE);
  rgb.release();
  check_cancelled(cancelled);
  if (recipe.quarter_turns != 0) {
    const int rotation = recipe.quarter_turns == 1   ? cv::ROTATE_90_CLOCKWISE
                         : recipe.quarter_turns == 2 ? cv::ROTATE_180
                                                     : cv::ROTATE_90_COUNTERCLOCKWISE;
    cv::rotate(warped, warped, rotation);
  }
  if (recipe.preset != Preset::original) {
    if (recipe.preset == Preset::natural || recipe.preset == Preset::clean) natural_color(warped);
    normalize_shadows(warped, recipe.shadow_strength);
    check_cancelled(cancelled);
    if (recipe.preset == Preset::clean) {
      // Restrained tone lift; no unsharp mask and no aggressive clipping.
      warped.convertTo(warped, -1, 1.025, 1);
    }
    if (recipe.preset == Preset::grayscale || recipe.preset == Preset::black_and_white) {
      cv::Mat gray;
      cv::cvtColor(warped, gray, cv::COLOR_RGB2GRAY);
      if (recipe.preset == Preset::black_and_white) {
        int window = std::clamp(int(std::min(gray.cols, gray.rows) * .025) | 1, 15, 101);
        cv::adaptiveThreshold(gray, gray, 255, cv::ADAPTIVE_THRESH_GAUSSIAN_C, cv::THRESH_BINARY,
                              window, 9);
      }
      cv::cvtColor(gray, warped, cv::COLOR_GRAY2RGB);
    }
  }
  check_cancelled(cancelled);
  return warped;
}
}  // namespace velin
