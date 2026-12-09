#import "Hapticlabs.h"
// Declares RCTDirectEventBlock, which the Swift header uses for HapticlabsVideoView's events
#import <React/RCTComponent.h>
#import <react_native_hapticlabs-Swift.h>

@implementation Hapticlabs

RCT_EXPORT_MODULE()

// Create an instance
HapticlabsImpl *hapticlabsInstance = [[HapticlabsImpl alloc] init];

// The player is called from the main queue
- (dispatch_queue_t)methodQueue {
  return dispatch_get_main_queue();
}

RCT_REMAP_METHOD(play, playWithId:(double)playbackId
                 format:(nonnull NSString *)format
                 path:(nonnull NSString *)path
                 hapticSupportLevel:(double)hapticSupportLevel
                 seek:(double)seek
                 amplitudeScale:(double)amplitudeScale
                 frequencyOffset:(double)frequencyOffset
                 durationScale:(double)durationScale
                 accuratePulses:(BOOL)accuratePulses
                 audioVolume:(double)audioVolume
                 videoViewId:(double)videoViewId
                 loop:(BOOL)loop
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  [hapticlabsInstance play:playbackId format:format path:path hapticSupportLevel:hapticSupportLevel seek:seek amplitudeScale:amplitudeScale frequencyOffset:frequencyOffset durationScale:durationScale accuratePulses:accuratePulses audioVolume:audioVolume videoViewId:videoViewId loop:loop resolve:resolve reject:reject];
}
RCT_REMAP_METHOD(playVideo, playVideoWithId:(double)playbackId
                 videoViewId:(double)videoViewId
                 seek:(double)seek
                 loop:(BOOL)loop
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  [hapticlabsInstance playVideo:playbackId videoViewId:videoViewId seek:seek loop:loop resolve:resolve reject:reject];
}
RCT_REMAP_METHOD(abortPlayback, abortPlaybackWithId:(double)playbackId){
  [hapticlabsInstance abortPlayback:playbackId];
}
RCT_REMAP_METHOD(preload, preloadFormat:(nonnull NSString *)format
                 path:(nonnull NSString *)path
                 hapticSupportLevel:(double)hapticSupportLevel
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  [hapticlabsInstance preload:format path:path hapticSupportLevel:hapticSupportLevel resolve:resolve reject:reject];
}
RCT_REMAP_METHOD(unload, unloadFormat:(nonnull NSString *)format
                 path:(nonnull NSString *)path
                 hapticSupportLevel:(double)hapticSupportLevel){
  [hapticlabsInstance unload:format path:path hapticSupportLevel:hapticSupportLevel];
}
RCT_REMAP_METHOD(unloadAll, unloadAllFormat:(nonnull NSString *)format){
  [hapticlabsInstance unloadAll:format];
}
RCT_REMAP_METHOD(clearCache, clearCacheSignature){
  [hapticlabsInstance clearCache];
}
RCT_REMAP_METHOD(getMetadata, getMetadataFormat:(nonnull NSString *)format
                 path:(nonnull NSString *)path
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  [hapticlabsInstance getMetadata:format path:path resolve:resolve reject:reject];
}
RCT_REMAP_METHOD(isAudioMuted, isAudioResolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  return [hapticlabsInstance isAudioMuted:resolve withRejecter:reject];
}
RCT_REMAP_METHOD(isHapticsMuted, isHapticsResolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  return [hapticlabsInstance isHapticsMuted:resolve withRejecter:reject];
}
RCT_REMAP_METHOD(playAndroidHaptics, playAndroidHapticsPath:(nonnull NSString *)directoryPath
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  // No-op on iOS
  resolve(nil);
}
RCT_REMAP_METHOD(playHLA, playHLAPath:(nonnull NSString *)path
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  // No-op on iOS
  resolve(nil);
}
RCT_REMAP_METHOD(playOGG, playOGGPath:(nonnull NSString *)path
                 resolve:(nonnull RCTPromiseResolveBlock) resolve
                 reject:(nonnull RCTPromiseRejectBlock) reject){
  // No-op on iOS
  resolve(nil);
}
RCT_REMAP_METHOD(playHAC, playHACPath:(nonnull NSString *)path
         resolve:(nonnull RCTPromiseResolveBlock) resolve
         reject:(nonnull RCTPromiseRejectBlock) reject){
  // No-op on iOS
  resolve(nil);
}
RCT_REMAP_METHOD(playPredefinedHaptics, playPredefinedHapticsArg:(nonnull NSString *)signal){
  [hapticlabsInstance playPredefinedIOSVibration:signal];
}
RCT_REMAP_METHOD(preloadAndroidHaptics, preloadAndroidHapticsPath:(nonnull NSString *)directoryPath){
  // No-op on iOS
}
RCT_REMAP_METHOD(preloadOGG, preloadOGGPath:(nonnull NSString *)path){
  // No-op on iOS
}
RCT_REMAP_METHOD(setAudioMute, setAudioMuteArg:(BOOL)mute){
  [hapticlabsInstance setAudioMute:mute];
}
RCT_REMAP_METHOD(setHapticsMute, setHapticsMuteArg:(BOOL)mute){
  [hapticlabsInstance setHapticsMute:mute];
}
RCT_REMAP_METHOD(unloadAllAndroidHaptics, unloadAllAndroidHapticsSignature){
  // No-op on iOS
}
RCT_REMAP_METHOD(unloadAndroidHaptics, unloadAndroidHapticsPath:(nonnull NSString *)path){
  // No-op on iOS
}
RCT_REMAP_METHOD(unloadOGG, unloadOGGPath:(nonnull NSString *)path){
  // No-op on iOS
}
RCT_REMAP_METHOD(getAndroidConstants, getAndroidConstantsResolve:(RCTPromiseResolveBlock)resolve
                 reject:(RCTPromiseRejectBlock)reject){
  // Return an empty dictionary as there are no Android constants on iOS
  resolve(@{});
}

// Thanks to this guard, we won't compile this code when we build for the old
// architecture.
#if RCT_NEW_ARCH_ENABLED
- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:
    (const facebook::react::ObjCTurboModule::InitParams &)params {
  return std::make_shared<facebook::react::NativeHapticlabsSpecJSI>(params);
}
#endif

- (nonnull NSDictionary *)getAndroidConstants {
  // Return an empty dictionary as there are no Android constants on iOS
  return @{};
}

- (void)play:(double)playbackId
      format:(nonnull NSString *)format
        path:(nonnull NSString *)path
hapticSupportLevel:(double)hapticSupportLevel
        seek:(double)seek
amplitudeScale:(double)amplitudeScale
frequencyOffset:(double)frequencyOffset
durationScale:(double)durationScale
accuratePulses:(BOOL)accuratePulses
 audioVolume:(double)audioVolume
 videoViewId:(double)videoViewId
        loop:(BOOL)loop
     resolve:(nonnull RCTPromiseResolveBlock)resolve
      reject:(nonnull RCTPromiseRejectBlock)reject {
  [hapticlabsInstance play:playbackId format:format path:path hapticSupportLevel:hapticSupportLevel seek:seek amplitudeScale:amplitudeScale frequencyOffset:frequencyOffset durationScale:durationScale accuratePulses:accuratePulses audioVolume:audioVolume videoViewId:videoViewId loop:loop resolve:resolve reject:reject];
}

- (void)playVideo:(double)playbackId
      videoViewId:(double)videoViewId
             seek:(double)seek
             loop:(BOOL)loop
          resolve:(nonnull RCTPromiseResolveBlock)resolve
           reject:(nonnull RCTPromiseRejectBlock)reject {
  [hapticlabsInstance playVideo:playbackId videoViewId:videoViewId seek:seek loop:loop resolve:resolve reject:reject];
}

- (void)abortPlayback:(double)playbackId {
  [hapticlabsInstance abortPlayback:playbackId];
}

- (void)preload:(nonnull NSString *)format
           path:(nonnull NSString *)path
hapticSupportLevel:(double)hapticSupportLevel
        resolve:(nonnull RCTPromiseResolveBlock)resolve
         reject:(nonnull RCTPromiseRejectBlock)reject {
  [hapticlabsInstance preload:format path:path hapticSupportLevel:hapticSupportLevel resolve:resolve reject:reject];
}

- (void)unload:(nonnull NSString *)format
          path:(nonnull NSString *)path
hapticSupportLevel:(double)hapticSupportLevel {
  [hapticlabsInstance unload:format path:path hapticSupportLevel:hapticSupportLevel];
}

- (void)unloadAll:(nonnull NSString *)format {
  [hapticlabsInstance unloadAll:format];
}

- (void)clearCache {
  [hapticlabsInstance clearCache];
}

- (void)getMetadata:(nonnull NSString *)format
               path:(nonnull NSString *)path
            resolve:(nonnull RCTPromiseResolveBlock)resolve
             reject:(nonnull RCTPromiseRejectBlock)reject {
  [hapticlabsInstance getMetadata:format path:path resolve:resolve reject:reject];
}

- (void)isAudioMuted:(nonnull RCTPromiseResolveBlock)resolve
              reject:(nonnull RCTPromiseRejectBlock)reject {
  [hapticlabsInstance isAudioMuted:resolve withRejecter:reject];
}

- (void)isHapticsMuted:(nonnull RCTPromiseResolveBlock)resolve
                reject:(nonnull RCTPromiseRejectBlock)reject {
  [hapticlabsInstance isHapticsMuted:resolve withRejecter:reject];
}

- (void)playAndroidHaptics:(nonnull NSString *)directoryPath
                   resolve:(nonnull RCTPromiseResolveBlock)resolve
                    reject:(nonnull RCTPromiseRejectBlock)reject {
  // No-op on iOS
  resolve(nil);
}

- (void)playHLA:(nonnull NSString *)path
        resolve:(nonnull RCTPromiseResolveBlock)resolve
         reject:(nonnull RCTPromiseRejectBlock)reject {
  // No-op on iOS
  resolve(nil);
}

- (void)playOGG:(nonnull NSString *)path
        resolve:(nonnull RCTPromiseResolveBlock)resolve
         reject:(nonnull RCTPromiseRejectBlock)reject {
  // No-op on iOS
  resolve(nil);
}

- (void)playHAC:(nonnull NSString *)path
        resolve:(nonnull RCTPromiseResolveBlock)resolve
         reject:(nonnull RCTPromiseRejectBlock)reject {
  // No-op on iOS
  resolve(nil);
}

- (void)playPredefinedHaptics:(nonnull NSString *)signal {
  [hapticlabsInstance playPredefinedIOSVibration:signal];
}

- (void)preloadAndroidHaptics:(nonnull NSString *)directoryPath {
  // No-op on iOS
}

- (void)preloadOGG:(nonnull NSString *)path {
  // No-op on iOS
}

- (void)setAudioMute:(BOOL)mute {
  [hapticlabsInstance setAudioMute:mute];
}

- (void)setHapticsMute:(BOOL)mute {
  [hapticlabsInstance setHapticsMute:mute];
}

- (void)unloadAllAndroidHaptics {
  // No-op on iOS
}

- (void)unloadAndroidHaptics:(nonnull NSString *)path {
  // No-op on iOS
}

- (void)unloadOGG:(nonnull NSString *)path {
  // No-op on iOS
}

@end
