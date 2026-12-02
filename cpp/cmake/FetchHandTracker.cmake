# Fetches the standalone hand-tracker library (ht::core and ht::ort) and
# aliases its model path cache variables for downstream targets.
#
# By default consumes the local sibling checkout via HC_HAND_TRACKER_DIR. Once
# hand-tracker is published, switch FetchContent_Declare to GIT_REPOSITORY +
# GIT_TAG and keep HC_HAND_TRACKER_DIR as an optional local override:
#
#   if(EXISTS "${HC_HAND_TRACKER_DIR}/CMakeLists.txt")
#     FetchContent_Declare(hand_tracker SOURCE_DIR "${HC_HAND_TRACKER_DIR}")
#   else()
#     FetchContent_Declare(
#       hand_tracker
#       GIT_REPOSITORY https://github.com/<owner>/hand-tracker.git
#       GIT_TAG        <pinned-tag-or-commit>
#     )
#   endif()

set(HC_HAND_TRACKER_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../hand-tracker"
    CACHE PATH "Path to local hand-tracker repo")

if(NOT EXISTS "${HC_HAND_TRACKER_DIR}/CMakeLists.txt")
  message(FATAL_ERROR
    "hand-tracker repository not found at '${HC_HAND_TRACKER_DIR}'. "
    "Pass -DHC_HAND_TRACKER_DIR=/path/to/hand-tracker when configuring.")
endif()

set(HT_BUILD_ORT ON CACHE BOOL "" FORCE)
set(HT_BUILD_C_API OFF CACHE BOOL "" FORCE)
set(HT_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(HT_BUILD_TOOLS OFF CACHE BOOL "" FORCE)

include(FetchContent)

FetchContent_Declare(
  hand_tracker
  SOURCE_DIR "${HC_HAND_TRACKER_DIR}"
)
FetchContent_MakeAvailable(hand_tracker)

set(HC_PALM_MODEL "${HT_PALM_MODEL}"
    CACHE INTERNAL "Absolute path to the palm-detection ONNX model" FORCE)
set(HC_LANDMARK_MODEL "${HT_LANDMARK_MODEL}"
    CACHE INTERNAL "Absolute path to the hand-landmark ONNX model" FORCE)
