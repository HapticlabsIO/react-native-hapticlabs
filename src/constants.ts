import { Platform } from 'react-native';
import NativeHapticlabs from './NativeHapticlabs';

/**
 * What the device and the app support: on Android as the native module reports
 * it, on iOS full support.
 */
export const constants =
  Platform.OS === 'android'
    ? NativeHapticlabs.getAndroidConstants?.() ??
      NativeHapticlabs.getConstants?.() ??
      {}
    : {
        hapticSupportLevel: 4 as const,
        areOnOffHapticsSupported: true,
        areAmplitudeControlHapticsSupported: true,
        areAudioCoupledHapticsSupported: true,
        areEnvelopeHapticsSupported: true,
        areVendorHapticsSupported: false,
        vendorHapticsVersion: null,
        resonanceFrequency: null,
        qFactor: null,
        minFrequency: null,
        maxFrequency: null,
        maxAcceleration: null,
        frequencyResponseKeys: null,
        frequencyResponseValues: null,
        envelopeControlPointMinDurationMillis: null,
        envelopeControlPointMaxDurationMillis: null,
        envelopeMaxDurationMillis: null,
        envelopeMaxControlPointCount: null,
        isVideoEnabled: true,
      };
