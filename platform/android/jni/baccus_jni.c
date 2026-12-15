#include "baccus_core.h"
#include "baccus_ui.h"
#include <jni.h>
JNIEXPORT jint JNICALL Java_app_kyrokageame_baccus_MainActivity_nativeFeatureCount(JNIEnv *env, jobject thiz) {
    (void)env;
    (void)thiz;
    return baccus_feature_count;
}
