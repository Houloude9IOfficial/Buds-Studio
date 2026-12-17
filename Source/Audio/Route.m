#include "Route.h"
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>
#import <CoreAudio/CoreAudio.h>
#import <Foundation/Foundation.h>
#include <math.h>
#include <stdatomic.h>
static AudioObjectID tap, aggregate;
static AudioDeviceIOProcID proc;
static _Atomic float target;
static atomic_int frames, signalSeen;
static float history[2][128], filtered[2][2], heading, rate;
static unsigned cursor;
void routeTurn(float degrees) { atomic_store(&target, degrees * M_PI / 180); }
int routeFrames(void) { return atomic_load(&frames); }
int routeSignal(void) { return atomic_load(&signalSeen); }
static OSStatus render(AudioDeviceID dev, const AudioTimeStamp *now,
                       const AudioBufferList *in, const AudioTimeStamp *it,
                       AudioBufferList *out, const AudioTimeStamp *ot,
                       void *ctx) {
  if (!in || !out || !in->mNumberBuffers || !out->mNumberBuffers)
    return 0;
  const AudioBuffer *a = &in->mBuffers[in->mNumberBuffers - 1];
  AudioBuffer *b = &out->mBuffers[0];
  if (!a->mData || !b->mData || a->mNumberChannels != 2 ||
      b->mNumberChannels != 2 || a->mDataByteSize != b->mDataByteSize)
    return 0;
  unsigned count = b->mDataByteSize / 8;
  float *x = a->mData, *y = b->mData;
  float delta = atomic_load(&target) - heading;
  heading += atan2f(sinf(delta), cosf(delta)) *
             (1 - expf(-1.0f * count / rate / 0.03f));
  float gain[2][2], lag[2][2], lp[2][2];
  // Two virtual speakers at +/-35 degrees. Model interaural delays,
  // high frequency head shadow and rear attenuation independently.
  for (int s = 0; s < 2; s++) {
    float az = heading + (s ? 0.611f : -0.611f);
    for (int e = 0; e < 2; e++) {
      float far = fmaxf(0, (e ? -1 : 1) * sinf(az)), rear = fmaxf(0, -cosf(az));
      lag[s][e] = rate * .00065f * far;
      gain[s][e] = .49f * (1 - .38f * far - .17f * rear);
      lp[s][e] = 1 - .76f * far - .18f * rear;
    }
  }
  float peak = 0;
  for (unsigned i = 0; i < count; i++) {
    float mix[2] = {0};
    for (int s = 0; s < 2; s++) {
      float input = x[2 * i + s];
      history[s][cursor] = input;
      for (int e = 0; e < 2; e++) {
        unsigned whole = (unsigned)lag[s][e], j = (cursor - whole) & 127;
        float f = lag[s][e] - whole;
        float sample = history[s][j] * (1 - f) + history[s][(j - 1) & 127] * f;
        filtered[s][e] += lp[s][e] * (sample - filtered[s][e]);
        mix[e] += gain[s][e] * filtered[s][e];
      }
    }
    for (int e = 0; e < 2; e++) {
      y[2 * i + e] = fminf(1, fmaxf(-1, mix[e]));
      peak = fmaxf(peak, fabsf(mix[e]));
    }
    cursor = (cursor + 1) & 127;
  }
  if (peak > .00001f)
    atomic_store(&signalSeen, 1);
  atomic_fetch_add(&frames, count);
  return 0;
}
static OSStatus readProp(AudioObjectID id, AudioObjectPropertySelector key,
                         UInt32 n, void *p) {
  AudioObjectPropertyAddress addr = {key, kAudioObjectPropertyScopeGlobal, 0};
  return AudioObjectGetPropertyData(id, &addr, 0, NULL, &n, p);
}
static NSString *stringProp(AudioObjectID id, AudioObjectPropertySelector key) {
  CFStringRef s = NULL;
  readProp(id, key, sizeof s, &s);
  return CFBridgingRelease(s);
}
void routeStop(void) {
  if (proc) {
    AudioDeviceStop(aggregate, proc);
    AudioDeviceDestroyIOProcID(aggregate, proc);
    proc = NULL;
  }
  if (aggregate) {
    AudioHardwareDestroyAggregateDevice(aggregate);
    aggregate = 0;
  }
  if (tap) {
    AudioHardwareDestroyProcessTap(tap);
    tap = 0;
  }
  memset(history, 0, sizeof history);
  memset(filtered, 0, sizeof filtered);
}
int routeStart(const char *name) {
  routeStop();
  frames = 0;
  signalSeen = 0;
  heading = 0;
  target = 0;
  AudioObjectID ids[256] = {0};
  NSString *uid = nil;
  if (readProp(1, kAudioHardwarePropertyDevices, sizeof ids, ids))
    return -1;
  for (int i = 0; i < 256 && ids[i]; i++) {
    if (![stringProp(ids[i], kAudioObjectPropertyName) isEqualToString:@(name)])
      continue;
    AudioObjectPropertyAddress a = {kAudioDevicePropertyStreamFormat,
                                    kAudioObjectPropertyScopeOutput, 0};
    AudioStreamBasicDescription fmt = {0};
    UInt32 n = sizeof fmt;
    if (!AudioObjectGetPropertyData(ids[i], &a, 0, NULL, &n, &fmt) &&
        fmt.mChannelsPerFrame == 2 &&
        (fmt.mSampleRate == 44100 || fmt.mSampleRate == 48000)) {
      uid = stringProp(ids[i], kAudioDevicePropertyDeviceUID);
      rate = fmt.mSampleRate;
      break;
    }
  }
  if (!uid)
    return -1;
  AudioObjectPropertyAddress addr = {
      kAudioHardwarePropertyTranslatePIDToProcessObject,
      kAudioObjectPropertyScopeGlobal, 0};
  pid_t pid = getpid();
  AudioObjectID own = 0;
  UInt32 n = sizeof own;
  if (AudioObjectGetPropertyData(1, &addr, sizeof pid, &pid, &n, &own) || !own)
    return -2;
  CATapDescription *desc = [[CATapDescription alloc]
      initStereoGlobalTapButExcludeProcesses:@[ @(own) ]];
  desc.name = @"Buds Studio Spatial Audio";
  desc.private = YES;
  desc.muteBehavior = CATapMutedWhenTapped;
  OSStatus rc = AudioHardwareCreateProcessTap(desc, &tap);
  if (rc)
    return rc;
  NSDictionary *config = @{
    @"name" : @"Buds Studio Spatial Output",
    @"uid" : NSUUID.UUID.UUIDString,
    @"private" : @YES,
    @"master" : uid,
    @"subdevices" : @[ @{@"uid" : uid} ],
    @"taps" : @[
      @{@"uid" : desc.UUID.UUIDString,
        @"drift" : @YES}
    ],
    @"tapautostart" : @YES
  };
  rc = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)config,
                                          &aggregate);
  if (!rc)
    rc = AudioDeviceCreateIOProcID(aggregate, render, NULL, &proc);
  if (!rc)
    rc = AudioDeviceStart(aggregate, proc);
  if (rc)
    routeStop();
  return rc;
}
