#include <jni.h>
#include <stdlib.h>
#include <string.h>
#include "tinyasr.h"

typedef struct {
    tinyasr_models *model;
    tinyasr_session *session;
} Stream;


// Each handle is confined to one capture worker.
JNIEXPORT void JNICALL Java_com_example_hearnote_TinyDecoder_closeStream(JNIEnv *env, jobject self, jlong handle) {
    Stream *s = (Stream *)handle;
    if (s->session) tinyasr_session_free(s->session);
    if (s->model) tinyasr_free(s->model);
    free(s);
}

JNIEXPORT jlong JNICALL Java_com_example_hearnote_TinyDecoder_openStream(JNIEnv *env, jobject self, jlong previous, jstring model, jstring vad, jstring language, jboolean eco, jbyteArray context) {
    Stream *s = previous ? (Stream*)previous : calloc(1, sizeof(Stream));
    if (!s) return 0;
    const char *path = (*env)->GetStringUTFChars(env, model, NULL);
    const char *voice = (*env)->GetStringUTFChars(env, vad, NULL);
    const char *lang = (*env)->GetStringUTFChars(env, language, NULL);
    char error[512] = "Model unavailable";
    if (s->session) tinyasr_session_free(s->session);
    if (!s->model) s->model = tinyasr_load_file(path, voice, error, sizeof(error));
    if (s->model) {
        tinyasr_set_threads(s->model, eco ? 1 : 2);
        s->session = tinyasr_session_new(s->model, lang, NULL, eco ? 1 : 4, eco, error, sizeof(error));
        jsize n = (*env)->GetArrayLength(env, context);
        if (s->session && n > 0 && n <= 4096) {
            char hint[4097];
            (*env)->GetByteArrayRegion(env, context, 0, n, (jbyte*)hint);
            hint[n] = 0;
            tinyasr_session_set_context(s->session, hint, NULL, NULL, 0);
        }
    }
    (*env)->ReleaseStringUTFChars(env, model, path);
    (*env)->ReleaseStringUTFChars(env, vad, voice);
    (*env)->ReleaseStringUTFChars(env, language, lang);
    if (!s->session) {
        Java_com_example_hearnote_TinyDecoder_closeStream(env, self, (jlong)s);
        (*env)->ThrowNew(env, (*env)->FindClass(env, "java/lang/IllegalStateException"), error);
        return 0;
    }
    return (jlong)s;
}

JNIEXPORT jbyteArray JNICALL Java_com_example_hearnote_TinyDecoder_decode(JNIEnv *env, jobject self, jlong handle, jshortArray input, jint n) {
    Stream *s = (Stream *)handle;
    const char *events;
    if (input) {
        jshort buffer[1600];
        float samples[1600];
        if (n <= 0 || n > 1600) return NULL;
        (*env)->GetShortArrayRegion(env, input, 0, n, buffer);
        for (int i = 0; i < n; i++) samples[i] = buffer[i] / 32768.f;
        events = tinyasr_session_push(s->session, samples, n);
    } else {
        events = tinyasr_session_finish(s->session);
    }
    if (!events || !strcmp(events, "[]")) return NULL;
    jsize size = strlen(events);
    jbyteArray bytes = (*env)->NewByteArray(env, size);
    if (bytes) (*env)->SetByteArrayRegion(env, bytes, 0, size, (const jbyte *)events);
    return bytes;
}

#include "tinylid.h"
#define LID(name) Java_com_example_hearnote_TinyDecoder_##name
JNIEXPORT jlong JNICALL LID(loadDetector)(JNIEnv *e, jobject self, jbyteArray model, jbyteArray vad) {
    jbyte *bytes = (*e)->GetByteArrayElements(e, model, NULL);
    if (!bytes) return 0;
    TinylidModel *m = tinylid_load((uint8_t*)bytes, (*e)->GetArrayLength(e, model));
    (*e)->ReleaseByteArrayElements(e, model, bytes, JNI_ABORT);
    if (!m) return 0;
    bytes = (*e)->GetByteArrayElements(e, vad, NULL);
    int ok = bytes && !tinylid_set_vad(m, (uint8_t*)bytes, (*e)->GetArrayLength(e, vad));
    if (bytes) (*e)->ReleaseByteArrayElements(e, vad, bytes, JNI_ABORT);
    if (!ok) { tinylid_free(m); return 0; }
    return (jlong)m;
}
JNIEXPORT void JNICALL LID(freeDetector)(JNIEnv *e, jobject self, jlong m) {
    tinylid_free((TinylidModel*)m);
}
JNIEXPORT jstring JNICALL LID(detect)(JNIEnv *e, jobject self, jlong m, jshortArray pcm, jint n, jstring candidates) {
    if (n <= 0 || n > (*e)->GetArrayLength(e, pcm)) return NULL;
    float *buf = malloc(n * sizeof(float));
    if (!buf) return NULL;
    jshort *data = (*e)->GetShortArrayElements(e, pcm, NULL);
    if (!data) { free(buf); return NULL; }
    for(int i=0;i<n;i++) buf[i] = data[i]/32768.f;
    (*e)->ReleaseShortArrayElements(e, pcm, data, JNI_ABORT);
    const char *langs = (*e)->GetStringUTFChars(e,candidates,NULL);
    char out[32];
    float p=0;
    int rc = tinylid_detect((TinylidModel*)m,buf,n,langs,out,sizeof(out),&p);
    (*e)->ReleaseStringUTFChars(e,candidates,langs);
    free(buf);
    return rc == 1 && p >= .45f ? (*e)->NewStringUTF(e,out) : NULL;
}

extern void *lc_meter_new(const uint8_t *, size_t);
extern float lc_meter_step(void *, const int16_t *, size_t);
extern void lc_meter_free(void *);
#define METER(name) Java_com_example_hearnote_VoiceMeter_##name
JNIEXPORT jlong JNICALL METER(create)(JNIEnv *e, jobject self, jbyteArray model) {
    jbyte *bytes = (*e)->GetByteArrayElements(e, model, NULL);
    if (!bytes) return 0;
    void *meter = lc_meter_new((uint8_t*)bytes, (*e)->GetArrayLength(e,model));
    (*e)->ReleaseByteArrayElements(e, model, bytes, JNI_ABORT);
    return (jlong)meter;
}
JNIEXPORT jfloat JNICALL METER(probability)(JNIEnv *e, jobject self, jlong handle, jshortArray input) {
    jshort *data = (*e)->GetShortArrayElements(e, input, NULL);
    if (!data) return 0;
    float p = lc_meter_step((void*)handle, data, (*e)->GetArrayLength(e,input));
    (*e)->ReleaseShortArrayElements(e, input, data, JNI_ABORT);
    return p;
}
JNIEXPORT void JNICALL METER(release)(JNIEnv *e, jobject self, jlong handle) {
    lc_meter_free((void*)handle);
}
