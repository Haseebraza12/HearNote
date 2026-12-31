#include <jni.h>
#include <whisper.h>
#include <string>
#include <vector>

#define LC(name) Java_com_example_listencare_WhisperDecoder_##name
extern "C" JNIEXPORT jlong JNICALL LC(load)(JNIEnv* env, jobject, jstring path) {
    auto p = whisper_context_default_params();
    p.use_gpu = false;
    auto file = env->GetStringUTFChars(path, nullptr);
    auto ctx = whisper_init_from_file_with_params(file, p);
    env->ReleaseStringUTFChars(path, file);
    return reinterpret_cast<jlong>(ctx);
}
extern "C" JNIEXPORT void JNICALL LC(freeModel)(JNIEnv*, jobject, jlong handle) {
    whisper_free(reinterpret_cast<whisper_context*>(handle));
}
// The caller supplies a bounded utterance and receives UTF-8 plus the mean token score.
extern "C" JNIEXPORT jbyteArray JNICALL LC(recognize)(JNIEnv* env, jobject, jlong handle, jshortArray input, jint n, jstring language, jbyteArray prompt, jint threads, jfloatArray score) {
    if (n <= 0 || n > env->GetArrayLength(input)) return nullptr;
    auto ctx = reinterpret_cast<whisper_context*>(handle);
    std::vector<float> samples(n);
    auto raw = env->GetShortArrayElements(input, nullptr);
    for(int i=0;i<n;i++) samples[i]=raw[i]/32768.f;
    env->ReleaseShortArrayElements(input,raw,JNI_ABORT);
    std::string hint(env->GetArrayLength(prompt), '\0');
    if(!hint.empty()) env->GetByteArrayRegion(prompt,0,hint.size(),reinterpret_cast<jbyte*>(hint.data()));
    auto p=whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    p.language=env->GetStringUTFChars(language,nullptr);
    p.n_threads=threads;
    p.translate=false;
    p.no_context=true;
    p.print_realtime=p.print_progress=p.print_timestamps=p.print_special=false;
    p.no_timestamps=true;
    p.suppress_nst=true;
    p.temperature_inc=0;
    p.greedy.best_of=1;
    p.initial_prompt=hint.empty()?nullptr:hint.c_str();
    int rc=whisper_full(ctx,p,samples.data(),n);
    env->ReleaseStringUTFChars(language,p.language);
    if(rc) return nullptr;
    std::string text;
    float sum=0;
    int tokens=0;
    for(int i=0;i<whisper_full_n_segments(ctx);i++){
        if(whisper_full_get_segment_no_speech_prob(ctx,i)>.75f) continue;
        text+=whisper_full_get_segment_text(ctx,i);
        for(int j=0;j<whisper_full_n_tokens(ctx,i);j++){
            if(whisper_full_get_token_id(ctx,i,j)>=whisper_token_eot(ctx)) continue;
            sum+=whisper_full_get_token_p(ctx,i,j);
            ++tokens;
        }
    }
    float mean=tokens?sum/tokens:0;
    env->SetFloatArrayRegion(score,0,1,&mean);
    auto result=env->NewByteArray(text.size());
    if(result) env->SetByteArrayRegion(result,0,text.size(),reinterpret_cast<const jbyte*>(text.data()));
    return result;
}
