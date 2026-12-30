// C interface of libyomeru_bridge.a (source: bridge/ and patches/ beside this file).
#pragma once

#ifdef __cplusplus
extern "C" {
#endif

// kind: advertise {id, port, txt} | connected | retry | connecting | checking |
// preparing | reading | sending | verifying. Called from any thread.
typedef void (*yomeru_music_callback)(void *context, const char *kind, const char *text);

// Blocks for up to 20 minutes; never call it on the main thread. Takes and
// returns JSON; the answer always has "code" ("ok" or what stopped it).
char *yomeru_music_run(const char *request, yomeru_music_callback callback, void *context);
void yomeru_music_free(char *answer);
void yomeru_music_cancel(void);

#ifdef __cplusplus
}
#endif
