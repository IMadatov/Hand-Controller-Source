#pragma once

#include "hc/metrics.hpp"
#include "ht/hand_tracker.hpp"

namespace hc {

// Adapts ht::ITimingSink callbacks into hc::Metrics stage samples.
// The referenced Metrics instance must outlive this sink, and this sink must
// outlive any tracker using it.
class MetricsTimingSink final : public ht::ITimingSink {
 public:
  explicit MetricsTimingSink(Metrics& metrics) : metrics_(metrics) {}

  void Record(ht::TimingStage stage, double ms) override {
    metrics_.Add(MapStage(stage), ms);
  }

 private:
  static Stage MapStage(ht::TimingStage stage) {
    switch (stage) {
      case ht::TimingStage::Preprocess: return Stage::Preprocess;
      case ht::TimingStage::PalmDetect: return Stage::PalmDetect;
      case ht::TimingStage::Landmark: return Stage::Landmark;
      case ht::TimingStage::Associate: return Stage::Associate;
      case ht::TimingStage::Total: return Stage::Total;
    }
    return Stage::Total;
  }

  Metrics& metrics_;
};

}  // namespace hc
