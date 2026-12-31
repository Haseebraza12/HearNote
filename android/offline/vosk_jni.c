#include <jni.h>
#include <stdlib.h>
extern void vosk_set_log_level(int);
extern void *vosk_model_new(const char *);
extern void vosk_model_free(void *);
extern void *vosk_recognizer_new(void *, float);
extern void vosk_recognizer_set_words(void *, int);
extern void vosk_recognizer_free(void *);
extern int vosk_recognizer_accept_waveform_s(void *, const short *, int);
extern const char *vosk_recognizer_result(void *);
extern const char *vosk_recognizer_partial_result(void *);
extern const char *vosk_recognizer_final_result(void *);
#define V(name) Java_com_example_listencare_VoskDecoder_##name

JNIEXPORT jlong JNICALL V(load)(JNIEnv *e, jobject self, jstring path) {
    vosk_set_log_level(-1);
    const char *dir = (*e)->GetStringUTFChars(e,path,NULL);
    void *model = vosk_model_new(dir);
    (*e)->ReleaseStringUTFChars(e,path,dir);
    if (!model) return 0;
    void *rec = vosk_recognizer_new(model,16000);
    vosk_model_free(model); // Recognizer retains its own reference.
    if (rec) vosk_recognizer_set_words(rec,1);
    return (jlong)rec;
}
JNIEXPORT void JNICALL V(release)(JNIEnv *e, jobject self, jlong h) {
    vosk_recognizer_free((void*)h);
}
JNIEXPORT jstring JNICALL V(feed)(JNIEnv *e, jobject self, jlong h, jshortArray audio) {
    void *rec = (void*)h;
    if (!audio) return (*e)->NewStringUTF(e,vosk_recognizer_final_result(rec));
    jshort *buf = (*e)->GetShortArrayElements(e,audio,NULL);
    if (!buf) return NULL;
    int rc = vosk_recognizer_accept_waveform_s(rec,buf,(*e)->GetArrayLength(e,audio));
    (*e)->ReleaseShortArrayElements(e,audio,buf,JNI_ABORT);
    if (rc < 0) return NULL;
    return (*e)->NewStringUTF(e,rc ? vosk_recognizer_result(rec) : vosk_recognizer_partial_result(rec));
}
