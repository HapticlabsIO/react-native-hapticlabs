#import <React/RCTViewManager.h>
#import <react_native_hapticlabs-Swift.h>

/// Makes the native views of the JS `HapticVideoView`. A legacy view manager, which the new
/// architecture renders through its interop layer, so that one implementation serves both
/// architectures.
@interface HapticlabsVideoViewManager : RCTViewManager
@end

@implementation HapticlabsVideoViewManager

RCT_EXPORT_MODULE(HapticlabsVideoView)

- (UIView *)view {
  return [[HapticlabsVideoView alloc] init];
}

RCT_EXPORT_VIEW_PROPERTY(source, NSString)
RCT_EXPORT_VIEW_PROPERTY(videoViewId, NSInteger)
RCT_EXPORT_VIEW_PROPERTY(onVideoLoad, RCTDirectEventBlock)
RCT_EXPORT_VIEW_PROPERTY(onVideoError, RCTDirectEventBlock)

@end
