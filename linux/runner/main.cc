#include "my_application.h"

#ifdef __GLIBC__
#include <malloc.h>
#endif

#ifdef __GLIBC__
// How often the memory that was freed goes back to the system, in seconds.
static constexpr gulong kTrimInterval = 30;

// On a thread of its own: it takes some milliseconds, and no frame may wait
// for them.
static gpointer give_memory_back(gpointer unused) {
  while (true) {
    g_usleep(kTrimInterval * G_USEC_PER_SEC);
    malloc_trim(0);
  }
  return nullptr;
}

// Each track is read by a thread of its own, up to a hundred megabytes of it.
// Left to itself the C library gives each thread a heap apart and keeps what
// is freed there: after a dozen tracks, hundreds of megabytes nobody uses.
// With two heaps the next track takes the room of the last, and what is left
// over is given back. Before any thread starts, or it has its heap already.
static void keep_memory_low() {
  mallopt(M_ARENA_MAX, 2);
  g_thread_unref(g_thread_new("memory", give_memory_back, nullptr));
}
#endif

int main(int argc, char** argv) {
#ifdef __GLIBC__
  keep_memory_low();
#endif
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
