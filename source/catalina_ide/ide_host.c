/*
 * ide_host.c - host program for the Catalina browser-based IDE.
 *
 * This is a small C program that embeds Lua 5.4 and gives it the few
 * operating system services that standard Lua lacks:
 *
 *    ide.listen(host, port)    -> server socket (non-blocking)
 *    server:accept()           -> client socket, or nil
 *    sock:recv([max])          -> data | nil,"wouldblock" | nil,"closed"
 *    sock:send(data)           -> bytes sent | nil,"wouldblock" | nil,"closed"
 *    sock:close()
 *    ide.select(socks, wsocks, timeout_ms) -> table of readable sockets,
 *                                             table of writable sockets
 *    ide.spawn(cmd, dir)       -> process (stdout and stderr merged)
 *    proc:read()               -> data ("" if none yet) | nil at end of output
 *    proc:status()             -> nil while running, else exit code
 *    proc:kill()
 *    proc:pid()
 *    ide.listdir(path)         -> array of {name=, dir=bool, size=, mtime=}
 *    ide.stat(path)            -> {dir=bool, size=, mtime=} | nil
 *    ide.mkdir(path)           -> true | nil,err
 *    ide.realpath(path)        -> absolute path | nil
 *    ide.getcwd()              -> current directory
 *    ide.sleep(ms)
 *    ide.clock_ms()            -> monotonic milliseconds
 *    ide.platform()            -> "windows" | "linux"
 *    ide.drives()              -> array of {path=, type=, label=} (Windows
 *                                 drive letters; empty on Linux)
 *    ide.random_hex(n)         -> n random bytes as hex
 *
 * Everything else (HTTP, the API, build commands) is written in Lua, in
 * the scripts found in the IDE's "lua" folder. The program runs
 * "main.lua" from that folder, passing the command line in "arg".
 *
 * The script folder is found in this order:
 *    1. the -L <dir> command line option
 *    2. the CATALINA_IDE environment variable
 *    3. $LCCDIR/catalina_ide/lua
 *    4. ./lua (relative to the current directory)
 *
 * This file is part of Catalina, and is released under the same terms.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <time.h>
#include <sys/types.h>
#include <sys/stat.h>

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <winsock2.h>
#  include <ws2tcpip.h>
#  include <windows.h>
#  include <direct.h>
#  include <io.h>
#  include <wincrypt.h>
   typedef SOCKET sock_t;
#  define BAD_SOCK INVALID_SOCKET
#  define sock_close closesocket
#  define PATH_SEP "\\"
#else
#  include <unistd.h>
#  include <fcntl.h>
#  include <signal.h>
#  include <dirent.h>
#  include <limits.h>
#  include <sys/socket.h>
#  include <sys/select.h>
#  include <sys/wait.h>
#  include <netinet/in.h>
#  include <netinet/tcp.h>
#  include <arpa/inet.h>
#  include <netdb.h>
   typedef int sock_t;
#  define BAD_SOCK (-1)
#  define sock_close close
#  define PATH_SEP "/"
#endif

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#define IDE_VERSION "0.1"

#define SOCK_MT "catalina_ide.socket"
#define PROC_MT "catalina_ide.process"

/* ------------------------------------------------------------------ */
/* sockets                                                            */
/* ------------------------------------------------------------------ */

typedef struct {
   sock_t fd;
   int listening;
} ide_sock;

static int sock_would_block(void) {
#ifdef _WIN32
   int e = WSAGetLastError();
   return (e == WSAEWOULDBLOCK) || (e == WSAEINPROGRESS);
#else
   return (errno == EAGAIN) || (errno == EWOULDBLOCK) || (errno == EINTR);
#endif
}

static void sock_set_nonblocking(sock_t fd) {
#ifdef _WIN32
   u_long mode = 1;
   ioctlsocket(fd, FIONBIO, &mode);
#else
   int flags = fcntl(fd, F_GETFL, 0);
   fcntl(fd, F_SETFL, flags | O_NONBLOCK);
#endif
}

static ide_sock *new_sock(lua_State *L, sock_t fd, int listening) {
   ide_sock *s = (ide_sock *)lua_newuserdatauv(L, sizeof(ide_sock), 0);
   s->fd = fd;
   s->listening = listening;
   luaL_setmetatable(L, SOCK_MT);
   return s;
}

static ide_sock *check_sock(lua_State *L, int idx) {
   return (ide_sock *)luaL_checkudata(L, idx, SOCK_MT);
}

/* ide.listen(host, port) */
static int l_listen(lua_State *L) {
   const char *host = luaL_optstring(L, 1, "127.0.0.1");
   int port = (int)luaL_checkinteger(L, 2);
   struct sockaddr_in addr;
   sock_t fd;
   int one = 1;

   fd = socket(AF_INET, SOCK_STREAM, 0);
   if (fd == BAD_SOCK) {
      lua_pushnil(L);
      lua_pushstring(L, "cannot create socket");
      return 2;
   }
#ifndef _WIN32
   /* on Windows SO_REUSEADDR would let two servers share a port */
   setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, (const char *)&one, sizeof(one));
#else
   (void)one;
#endif
   memset(&addr, 0, sizeof(addr));
   addr.sin_family = AF_INET;
   addr.sin_port = htons((unsigned short)port);
   if (inet_pton(AF_INET, host, &addr.sin_addr) != 1) {
      sock_close(fd);
      lua_pushnil(L);
      lua_pushstring(L, "bad host address");
      return 2;
   }
   if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
      sock_close(fd);
      lua_pushnil(L);
      lua_pushstring(L, "address in use");
      return 2;
   }
   if (listen(fd, 16) != 0) {
      sock_close(fd);
      lua_pushnil(L);
      lua_pushstring(L, "cannot listen");
      return 2;
   }
   sock_set_nonblocking(fd);
   new_sock(L, fd, 1);
   return 1;
}

static int l_sock_accept(lua_State *L) {
   ide_sock *s = check_sock(L, 1);
   struct sockaddr_in addr;
   socklen_t len = sizeof(addr);
   sock_t fd;
   int one = 1;

   if (s->fd == BAD_SOCK) {
      return 0;
   }
   fd = accept(s->fd, (struct sockaddr *)&addr, &len);
   if (fd == BAD_SOCK) {
      return 0;
   }
   sock_set_nonblocking(fd);
   setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, (const char *)&one, sizeof(one));
   new_sock(L, fd, 0);
   return 1;
}

static int l_sock_recv(lua_State *L) {
   ide_sock *s = check_sock(L, 1);
   int max = (int)luaL_optinteger(L, 2, 65536);
   char buf[65536];
   int n;

   if (s->fd == BAD_SOCK) {
      lua_pushnil(L);
      lua_pushstring(L, "closed");
      return 2;
   }
   if (max > (int)sizeof(buf)) {
      max = sizeof(buf);
   }
   n = (int)recv(s->fd, buf, max, 0);
   if (n > 0) {
      lua_pushlstring(L, buf, n);
      return 1;
   }
   lua_pushnil(L);
   if ((n < 0) && sock_would_block()) {
      lua_pushstring(L, "wouldblock");
   }
   else {
      lua_pushstring(L, "closed");
   }
   return 2;
}

static int l_sock_send(lua_State *L) {
   ide_sock *s = check_sock(L, 1);
   size_t len;
   const char *data = luaL_checklstring(L, 2, &len);
   int n;

   if (s->fd == BAD_SOCK) {
      lua_pushnil(L);
      lua_pushstring(L, "closed");
      return 2;
   }
   if (len == 0) {
      lua_pushinteger(L, 0);
      return 1;
   }
#ifdef MSG_NOSIGNAL
   n = (int)send(s->fd, data, (int)len, MSG_NOSIGNAL);
#else
   n = (int)send(s->fd, data, (int)len, 0);
#endif
   if (n >= 0) {
      lua_pushinteger(L, n);
      return 1;
   }
   lua_pushnil(L);
   lua_pushstring(L, sock_would_block() ? "wouldblock" : "closed");
   return 2;
}

static int l_sock_close(lua_State *L) {
   ide_sock *s = check_sock(L, 1);
   if (s->fd != BAD_SOCK) {
      sock_close(s->fd);
      s->fd = BAD_SOCK;
   }
   return 0;
}

static int l_sock_tostring(lua_State *L) {
   ide_sock *s = check_sock(L, 1);
   lua_pushfstring(L, "socket(%d)", (int)s->fd);
   return 1;
}

/* ide.select(read_socks, write_socks, timeout_ms) */
static int l_select(lua_State *L) {
   fd_set rset, wset;
   struct timeval tv;
   int timeout = (int)luaL_optinteger(L, 3, 0);
   sock_t maxfd = 0;
   int count = 0;
   int i, n, r;
   int has_w = lua_istable(L, 2);

   luaL_checktype(L, 1, LUA_TTABLE);
   FD_ZERO(&rset);
   FD_ZERO(&wset);

   n = (int)luaL_len(L, 1);
   for (i = 1; i <= n; i++) {
      ide_sock *s;
      lua_rawgeti(L, 1, i);
      s = check_sock(L, -1);
      lua_pop(L, 1);
      if ((s->fd != BAD_SOCK) && (count < FD_SETSIZE)) {
         FD_SET(s->fd, &rset);
         if (s->fd > maxfd) maxfd = s->fd;
         count++;
      }
   }
   if (has_w) {
      n = (int)luaL_len(L, 2);
      for (i = 1; i <= n; i++) {
         ide_sock *s;
         lua_rawgeti(L, 2, i);
         s = check_sock(L, -1);
         lua_pop(L, 1);
         if ((s->fd != BAD_SOCK) && (count < FD_SETSIZE)) {
            FD_SET(s->fd, &wset);
            if (s->fd > maxfd) maxfd = s->fd;
            count++;
         }
      }
   }
   tv.tv_sec = timeout / 1000;
   tv.tv_usec = (timeout % 1000) * 1000;

   if (count == 0) {
      /* Windows select fails with no sockets, so just sleep */
#ifdef _WIN32
      Sleep(timeout);
#else
      select(0, NULL, NULL, NULL, &tv);
#endif
      lua_newtable(L);
      lua_newtable(L);
      return 2;
   }

   r = select((int)maxfd + 1, &rset, has_w ? &wset : NULL, NULL, &tv);

   lua_newtable(L);
   if (r > 0) {
      int k = 1;
      n = (int)luaL_len(L, 1);
      for (i = 1; i <= n; i++) {
         ide_sock *s;
         lua_rawgeti(L, 1, i);
         s = check_sock(L, -1);
         if ((s->fd != BAD_SOCK) && FD_ISSET(s->fd, &rset)) {
            lua_rawseti(L, -2, k++);
         }
         else {
            lua_pop(L, 1);
         }
      }
   }
   lua_newtable(L);
   if ((r > 0) && has_w) {
      int k = 1;
      n = (int)luaL_len(L, 2);
      for (i = 1; i <= n; i++) {
         ide_sock *s;
         lua_rawgeti(L, 2, i);
         s = check_sock(L, -1);
         if ((s->fd != BAD_SOCK) && FD_ISSET(s->fd, &wset)) {
            lua_rawseti(L, -2, k++);
         }
         else {
            lua_pop(L, 1);
         }
      }
   }
   return 2;
}

/* ------------------------------------------------------------------ */
/* processes                                                          */
/* ------------------------------------------------------------------ */

typedef struct {
#ifdef _WIN32
   HANDLE process;
   HANDLE job;
   HANDLE out;     /* read end of the output pipe */
   DWORD pid;
#else
   pid_t pid;
   int out;        /* read end of the output pipe */
#endif
   int running;
   int exit_code;
   int eof;
} ide_proc;

static ide_proc *check_proc(lua_State *L, int idx) {
   return (ide_proc *)luaL_checkudata(L, idx, PROC_MT);
}

#ifdef _WIN32

/* convert UTF-8 to a newly allocated wide string */
static wchar_t *utf8_to_wide(const char *s) {
   int n = MultiByteToWideChar(CP_UTF8, 0, s, -1, NULL, 0);
   wchar_t *w = (wchar_t *)malloc(sizeof(wchar_t) * (n + 1));
   if (w != NULL) {
      MultiByteToWideChar(CP_UTF8, 0, s, -1, w, n);
   }
   return w;
}

#endif

/*
 * ide.spawn(command, dir) - run command using the system shell
 * (cmd.exe on Windows, /bin/sh on Linux) in directory dir, with
 * stdout and stderr merged into one pipe that proc:read() reads.
 */
static int l_spawn(lua_State *L) {
   const char *cmd = luaL_checkstring(L, 1);
   const char *dir = luaL_optstring(L, 2, NULL);
   ide_proc *p;

#ifdef _WIN32
   SECURITY_ATTRIBUTES sa;
   HANDLE rd = NULL, wr = NULL, nul;
   STARTUPINFOW si;
   PROCESS_INFORMATION pi;
   const char *comspec = getenv("COMSPEC");
   char *line;
   wchar_t *wline, *wdir = NULL;
   size_t len;
   BOOL ok;
   JOBOBJECT_EXTENDED_LIMIT_INFORMATION jli;

   memset(&sa, 0, sizeof(sa));
   sa.nLength = sizeof(sa);
   sa.bInheritHandle = TRUE;
   if (!CreatePipe(&rd, &wr, &sa, 0)) {
      lua_pushnil(L);
      lua_pushstring(L, "cannot create pipe");
      return 2;
   }
   SetHandleInformation(rd, HANDLE_FLAG_INHERIT, 0);
   nul = CreateFileA("NUL", GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE,
                     &sa, OPEN_EXISTING, 0, NULL);

   if (comspec == NULL) {
      comspec = "cmd.exe";
   }
   /* cmd /s /c "command" keeps the quotes inside command intact */
   len = strlen(comspec) + strlen(cmd) + 32;
   line = (char *)malloc(len);
   snprintf(line, len, "\"%s\" /s /c \"%s\"", comspec, cmd);
   wline = utf8_to_wide(line);
   free(line);
   if ((dir != NULL) && (*dir != '\0')) {
      wdir = utf8_to_wide(dir);
   }

   memset(&si, 0, sizeof(si));
   si.cb = sizeof(si);
   si.dwFlags = STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW;
   si.wShowWindow = SW_HIDE;
   si.hStdInput = nul;
   si.hStdOutput = wr;
   si.hStdError = wr;
   memset(&pi, 0, sizeof(pi));

   ok = CreateProcessW(NULL, wline, NULL, NULL, TRUE,
                       CREATE_NEW_PROCESS_GROUP | CREATE_SUSPENDED
                       | CREATE_NO_WINDOW,
                       NULL, wdir, &si, &pi);
   free(wline);
   free(wdir);
   CloseHandle(wr);
   if (nul != INVALID_HANDLE_VALUE) {
      CloseHandle(nul);
   }
   if (!ok) {
      CloseHandle(rd);
      lua_pushnil(L);
      lua_pushfstring(L, "cannot run command (error %d)", (int)GetLastError());
      return 2;
   }
   p = (ide_proc *)lua_newuserdatauv(L, sizeof(ide_proc), 0);
   memset(p, 0, sizeof(*p));
   /* put the process in a job, so kill() stops everything it started */
   p->job = CreateJobObject(NULL, NULL);
   if (p->job != NULL) {
      /* allow programs to break away (e.g. "start" a terminal emulator) */
      memset(&jli, 0, sizeof(jli));
      jli.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_BREAKAWAY_OK;
      SetInformationJobObject(p->job, JobObjectExtendedLimitInformation,
                              &jli, sizeof(jli));
      AssignProcessToJobObject(p->job, pi.hProcess);
   }
   ResumeThread(pi.hThread);
   CloseHandle(pi.hThread);
   p->process = pi.hProcess;
   p->pid = pi.dwProcessId;
   p->out = rd;
   p->running = 1;
   p->exit_code = -1;
   p->eof = 0;
#else
   int fds[2];
   pid_t pid;

   if (pipe(fds) != 0) {
      lua_pushnil(L);
      lua_pushstring(L, "cannot create pipe");
      return 2;
   }
   pid = fork();
   if (pid < 0) {
      close(fds[0]);
      close(fds[1]);
      lua_pushnil(L);
      lua_pushstring(L, "cannot fork");
      return 2;
   }
   if (pid == 0) {
      int nul = open("/dev/null", O_RDONLY);
      /* child: own process group, so kill() stops everything it started */
      setpgid(0, 0);
      if (nul >= 0) {
         dup2(nul, 0);
         close(nul);
      }
      dup2(fds[1], 1);
      dup2(fds[1], 2);
      close(fds[0]);
      close(fds[1]);
      if ((dir != NULL) && (*dir != '\0') && (chdir(dir) != 0)) {
         fprintf(stderr, "cannot change to directory %s\n", dir);
         _exit(127);
      }
      signal(SIGPIPE, SIG_DFL);
      execl("/bin/sh", "sh", "-c", cmd, (char *)NULL);
      _exit(127);
   }
   close(fds[1]);
   fcntl(fds[0], F_SETFL, fcntl(fds[0], F_GETFL, 0) | O_NONBLOCK);
   p = (ide_proc *)lua_newuserdatauv(L, sizeof(ide_proc), 0);
   memset(p, 0, sizeof(*p));
   p->pid = pid;
   p->out = fds[0];
   p->running = 1;
   p->exit_code = -1;
   p->eof = 0;
#endif
   luaL_setmetatable(L, PROC_MT);
   return 1;
}

/* proc:read() - returns available output, "" if none, nil at end */
static int l_proc_read(lua_State *L) {
   ide_proc *p = check_proc(L, 1);
   char buf[16384];

   if (p->eof) {
      lua_pushnil(L);
      return 1;
   }
#ifdef _WIN32
   {
      DWORD avail = 0, got = 0;
      if (!PeekNamedPipe(p->out, NULL, 0, NULL, &avail, NULL)) {
         /* broken pipe - the process (and its children) closed it */
         p->eof = 1;
         CloseHandle(p->out);
         p->out = NULL;
         lua_pushnil(L);
         return 1;
      }
      if (avail == 0) {
         lua_pushliteral(L, "");
         return 1;
      }
      if (avail > sizeof(buf)) {
         avail = sizeof(buf);
      }
      if (!ReadFile(p->out, buf, avail, &got, NULL) || (got == 0)) {
         p->eof = 1;
         CloseHandle(p->out);
         p->out = NULL;
         lua_pushnil(L);
         return 1;
      }
      lua_pushlstring(L, buf, got);
      return 1;
   }
#else
   {
      ssize_t n = read(p->out, buf, sizeof(buf));
      if (n > 0) {
         lua_pushlstring(L, buf, (size_t)n);
         return 1;
      }
      if ((n < 0) && ((errno == EAGAIN) || (errno == EWOULDBLOCK) || (errno == EINTR))) {
         lua_pushliteral(L, "");
         return 1;
      }
      p->eof = 1;
      close(p->out);
      p->out = -1;
      lua_pushnil(L);
      return 1;
   }
#endif
}

static void proc_poll(ide_proc *p) {
   if (!p->running) {
      return;
   }
#ifdef _WIN32
   {
      DWORD code;
      if (WaitForSingleObject(p->process, 0) == WAIT_OBJECT_0) {
         GetExitCodeProcess(p->process, &code);
         p->exit_code = (int)code;
         p->running = 0;
      }
   }
#else
   {
      int st;
      pid_t r = waitpid(p->pid, &st, WNOHANG);
      if (r == p->pid) {
         if (WIFEXITED(st)) {
            p->exit_code = WEXITSTATUS(st);
         }
         else if (WIFSIGNALED(st)) {
            p->exit_code = 128 + WTERMSIG(st);
         }
         p->running = 0;
      }
      else if (r < 0) {
         p->running = 0;
      }
   }
#endif
}

/* proc:status() - nil while running, else the exit code */
static int l_proc_status(lua_State *L) {
   ide_proc *p = check_proc(L, 1);
   proc_poll(p);
   if (p->running) {
      lua_pushnil(L);
   }
   else {
      lua_pushinteger(L, p->exit_code);
   }
   return 1;
}

static void proc_kill(ide_proc *p) {
   proc_poll(p);
   if (!p->running) {
      return;
   }
#ifdef _WIN32
   if (p->job != NULL) {
      TerminateJobObject(p->job, 1);
   }
   else {
      TerminateProcess(p->process, 1);
   }
#else
   kill(-p->pid, SIGTERM);
   kill(p->pid, SIGTERM);
#endif
}

static int l_proc_kill(lua_State *L) {
   proc_kill(check_proc(L, 1));
   return 0;
}

static int l_proc_pid(lua_State *L) {
   ide_proc *p = check_proc(L, 1);
   lua_pushinteger(L, (lua_Integer)p->pid);
   return 1;
}

/* collecting a process object does not kill it - use proc:kill() */
static int l_proc_gc(lua_State *L) {
   ide_proc *p = check_proc(L, 1);
   proc_poll(p);
#ifdef _WIN32
   if (p->out != NULL) CloseHandle(p->out);
   if (p->process != NULL) CloseHandle(p->process);
   if (p->job != NULL) CloseHandle(p->job);
   p->out = p->process = p->job = NULL;
#else
   if (p->out >= 0) close(p->out);
   p->out = -1;
   if (p->running) {
      /* reap it if it has gone, otherwise leave it to init */
      waitpid(p->pid, NULL, WNOHANG);
   }
#endif
   return 0;
}

/* ------------------------------------------------------------------ */
/* file system                                                        */
/* ------------------------------------------------------------------ */

static void push_stat_fields(lua_State *L, int is_dir, double size, double mtime) {
   lua_pushboolean(L, is_dir);
   lua_setfield(L, -2, "dir");
   lua_pushnumber(L, size);
   lua_setfield(L, -2, "size");
   lua_pushnumber(L, mtime);
   lua_setfield(L, -2, "mtime");
}

#ifdef _WIN32

static char *wide_to_utf8(const wchar_t *w) {
   int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, NULL, 0, NULL, NULL);
   char *s = (char *)malloc(n + 1);
   if (s != NULL) {
      WideCharToMultiByte(CP_UTF8, 0, w, -1, s, n, NULL, NULL);
   }
   return s;
}

static double filetime_to_unix(FILETIME ft) {
   unsigned long long t = ((unsigned long long)ft.dwHighDateTime << 32)
                          | ft.dwLowDateTime;
   return (double)(t / 10000000ULL) - 11644473600.0;
}

#endif

static int l_listdir(lua_State *L) {
   const char *path = luaL_checkstring(L, 1);
   int k = 1;
#ifdef _WIN32
   WIN32_FIND_DATAW fd;
   HANDLE h;
   char *pattern;
   wchar_t *wpattern;
   size_t len = strlen(path) + 4;

   pattern = (char *)malloc(len);
   snprintf(pattern, len, "%s\\*", path);
   wpattern = utf8_to_wide(pattern);
   free(pattern);
   h = FindFirstFileW(wpattern, &fd);
   free(wpattern);
   if (h == INVALID_HANDLE_VALUE) {
      lua_pushnil(L);
      lua_pushstring(L, "cannot read directory");
      return 2;
   }
   lua_newtable(L);
   do {
      char *name = wide_to_utf8(fd.cFileName);
      if ((name != NULL) && strcmp(name, ".") && strcmp(name, "..")) {
         lua_newtable(L);
         lua_pushstring(L, name);
         lua_setfield(L, -2, "name");
         push_stat_fields(L, (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0,
            (double)(((unsigned long long)fd.nFileSizeHigh << 32) | fd.nFileSizeLow),
            filetime_to_unix(fd.ftLastWriteTime));
         lua_rawseti(L, -2, k++);
      }
      free(name);
   } while (FindNextFileW(h, &fd));
   FindClose(h);
#else
   DIR *d = opendir(path);
   struct dirent *e;
   if (d == NULL) {
      lua_pushnil(L);
      lua_pushstring(L, strerror(errno));
      return 2;
   }
   lua_newtable(L);
   while ((e = readdir(d)) != NULL) {
      struct stat st;
      char *full;
      size_t len;
      if (!strcmp(e->d_name, ".") || !strcmp(e->d_name, "..")) {
         continue;
      }
      len = strlen(path) + strlen(e->d_name) + 2;
      full = (char *)malloc(len);
      snprintf(full, len, "%s/%s", path, e->d_name);
      if (stat(full, &st) == 0) {
         lua_newtable(L);
         lua_pushstring(L, e->d_name);
         lua_setfield(L, -2, "name");
         push_stat_fields(L, S_ISDIR(st.st_mode), (double)st.st_size,
                          (double)st.st_mtime);
         lua_rawseti(L, -2, k++);
      }
      free(full);
   }
   closedir(d);
#endif
   return 1;
}

static int l_stat(lua_State *L) {
   const char *path = luaL_checkstring(L, 1);
#ifdef _WIN32
   WIN32_FILE_ATTRIBUTE_DATA fa;
   wchar_t *w = utf8_to_wide(path);
   BOOL ok = GetFileAttributesExW(w, GetFileExInfoStandard, &fa);
   free(w);
   if (!ok) {
      lua_pushnil(L);
      return 1;
   }
   lua_newtable(L);
   push_stat_fields(L, (fa.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0,
      (double)(((unsigned long long)fa.nFileSizeHigh << 32) | fa.nFileSizeLow),
      filetime_to_unix(fa.ftLastWriteTime));
#else
   struct stat st;
   if (stat(path, &st) != 0) {
      lua_pushnil(L);
      return 1;
   }
   lua_newtable(L);
   push_stat_fields(L, S_ISDIR(st.st_mode), (double)st.st_size,
                    (double)st.st_mtime);
#endif
   return 1;
}

static int l_mkdir(lua_State *L) {
   const char *path = luaL_checkstring(L, 1);
   int r;
#ifdef _WIN32
   wchar_t *w = utf8_to_wide(path);
   r = _wmkdir(w);
   free(w);
#else
   r = mkdir(path, 0777);
#endif
   if (r == 0) {
      lua_pushboolean(L, 1);
      return 1;
   }
   lua_pushnil(L);
   lua_pushstring(L, strerror(errno));
   return 2;
}

static int l_realpath(lua_State *L) {
   const char *path = luaL_checkstring(L, 1);
#ifdef _WIN32
   wchar_t *w = utf8_to_wide(path);
   wchar_t full[4096];
   DWORD n = GetFullPathNameW(w, 4096, full, NULL);
   free(w);
   if ((n == 0) || (n >= 4096)) {
      lua_pushnil(L);
      return 1;
   }
   {
      char *s = wide_to_utf8(full);
      lua_pushstring(L, s);
      free(s);
   }
#else
   char full[PATH_MAX];
   if (realpath(path, full) == NULL) {
      lua_pushnil(L);
      return 1;
   }
   lua_pushstring(L, full);
#endif
   return 1;
}

static int l_getcwd(lua_State *L) {
#ifdef _WIN32
   wchar_t buf[4096];
   if (_wgetcwd(buf, 4096) != NULL) {
      char *s = wide_to_utf8(buf);
      lua_pushstring(L, s);
      free(s);
      return 1;
   }
#else
   char buf[PATH_MAX];
   if (getcwd(buf, sizeof(buf)) != NULL) {
      lua_pushstring(L, buf);
      return 1;
   }
#endif
   lua_pushnil(L);
   return 1;
}

/* ------------------------------------------------------------------ */
/* miscellaneous                                                      */
/* ------------------------------------------------------------------ */

static int l_sleep(lua_State *L) {
   int ms = (int)luaL_checkinteger(L, 1);
#ifdef _WIN32
   Sleep(ms);
#else
   struct timespec ts;
   ts.tv_sec = ms / 1000;
   ts.tv_nsec = (long)(ms % 1000) * 1000000L;
   nanosleep(&ts, NULL);
#endif
   return 0;
}

static int l_clock_ms(lua_State *L) {
#ifdef _WIN32
   lua_pushinteger(L, (lua_Integer)GetTickCount64());
#else
   struct timespec ts;
   clock_gettime(CLOCK_MONOTONIC, &ts);
   lua_pushinteger(L, (lua_Integer)ts.tv_sec * 1000 + ts.tv_nsec / 1000000);
#endif
   return 1;
}

static int l_platform(lua_State *L) {
#ifdef _WIN32
   lua_pushliteral(L, "windows");
#else
   lua_pushliteral(L, "linux");
#endif
   return 1;
}

/*
 * List the drives on Windows, for the file dialog's Places list. The
 * volume label is only read for fixed drives, because asking a removable,
 * network or CD drive can take a long time (or wait for a disk).
 */
static int l_drives(lua_State *L) {
   lua_newtable(L);
#ifdef _WIN32
   {
      DWORD mask = GetLogicalDrives();
      int i, n = 0;
      for (i = 0; i < 26; i++) {
         wchar_t root[4];
         char path[4];
         const char *type;
         UINT t;
         if (!(mask & (1u << i))) continue;
         root[0] = (wchar_t)(L'A' + i); root[1] = L':'; root[2] = L'\\'; root[3] = 0;
         path[0] = (char)('A' + i); path[1] = ':'; path[2] = '/'; path[3] = 0;
         t = GetDriveTypeW(root);
         switch (t) {
            case DRIVE_REMOVABLE: type = "removable"; break;
            case DRIVE_FIXED:     type = "fixed"; break;
            case DRIVE_REMOTE:    type = "network"; break;
            case DRIVE_CDROM:     type = "cdrom"; break;
            case DRIVE_RAMDISK:   type = "ram"; break;
            default:              type = "unknown"; break;
         }
         if (t == DRIVE_NO_ROOT_DIR) continue;
         lua_newtable(L);
         lua_pushstring(L, path);
         lua_setfield(L, -2, "path");
         lua_pushstring(L, type);
         lua_setfield(L, -2, "type");
         if (t == DRIVE_FIXED || t == DRIVE_RAMDISK) {
            wchar_t label[MAX_PATH + 1];
            UINT old = SetErrorMode(SEM_FAILCRITICALERRORS);
            if (GetVolumeInformationW(root, label, MAX_PATH + 1,
                                      NULL, NULL, NULL, NULL, 0)
                && label[0] != 0) {
               char *s = wide_to_utf8(label);
               if (s != NULL) {
                  lua_pushstring(L, s);
                  lua_setfield(L, -2, "label");
                  free(s);
               }
            }
            SetErrorMode(old);
         }
         lua_rawseti(L, -2, ++n);
      }
   }
#endif
   return 1;
}

static int l_random_hex(lua_State *L) {
   int n = (int)luaL_optinteger(L, 1, 16);
   unsigned char buf[64];
   char hex[129];
   int i, ok = 0;

   if (n > 64) n = 64;
   if (n < 1) n = 1;
#ifdef _WIN32
   {
      HCRYPTPROV prov;
      if (CryptAcquireContext(&prov, NULL, NULL, PROV_RSA_FULL,
                              CRYPT_VERIFYCONTEXT)) {
         ok = CryptGenRandom(prov, n, buf);
         CryptReleaseContext(prov, 0);
      }
   }
#else
   {
      FILE *f = fopen("/dev/urandom", "rb");
      if (f != NULL) {
         ok = (fread(buf, 1, n, f) == (size_t)n);
         fclose(f);
      }
   }
#endif
   if (!ok) {
      return luaL_error(L, "no source of random numbers");
   }
   for (i = 0; i < n; i++) {
      snprintf(hex + 2 * i, 3, "%02x", buf[i]);
   }
   lua_pushlstring(L, hex, 2 * n);
   return 1;
}

static const luaL_Reg ide_funcs[] = {
   {"listen", l_listen},
   {"select", l_select},
   {"spawn", l_spawn},
   {"listdir", l_listdir},
   {"stat", l_stat},
   {"mkdir", l_mkdir},
   {"realpath", l_realpath},
   {"getcwd", l_getcwd},
   {"sleep", l_sleep},
   {"clock_ms", l_clock_ms},
   {"platform", l_platform},
   {"drives", l_drives},
   {"random_hex", l_random_hex},
   {NULL, NULL}
};

static const luaL_Reg sock_methods[] = {
   {"accept", l_sock_accept},
   {"recv", l_sock_recv},
   {"send", l_sock_send},
   {"close", l_sock_close},
   {NULL, NULL}
};

static const luaL_Reg proc_methods[] = {
   {"read", l_proc_read},
   {"status", l_proc_status},
   {"kill", l_proc_kill},
   {"pid", l_proc_pid},
   {NULL, NULL}
};

static int luaopen_ide(lua_State *L) {
   luaL_newmetatable(L, SOCK_MT);
   luaL_newlib(L, sock_methods);
   lua_setfield(L, -2, "__index");
   lua_pushcfunction(L, l_sock_close);
   lua_setfield(L, -2, "__gc");
   lua_pushcfunction(L, l_sock_tostring);
   lua_setfield(L, -2, "__tostring");
   lua_pop(L, 1);

   luaL_newmetatable(L, PROC_MT);
   luaL_newlib(L, proc_methods);
   lua_setfield(L, -2, "__index");
   lua_pushcfunction(L, l_proc_gc);
   lua_setfield(L, -2, "__gc");
   lua_pop(L, 1);

   luaL_newlib(L, ide_funcs);
   lua_pushliteral(L, IDE_VERSION);
   lua_setfield(L, -2, "version");
   lua_pushliteral(L, PATH_SEP);
   lua_setfield(L, -2, "sep");
   return 1;
}

/* ------------------------------------------------------------------ */
/* main                                                               */
/* ------------------------------------------------------------------ */

static int dir_exists(const char *path) {
   struct stat st;
   return (stat(path, &st) == 0) && ((st.st_mode & S_IFMT) == S_IFDIR);
}

static int traceback(lua_State *L) {
   const char *msg = lua_tostring(L, 1);
   luaL_traceback(L, L, msg ? msg : "(error object is not a string)", 1);
   return 1;
}

int main(int argc, char *argv[]) {
   lua_State *L;
   char script_dir[4096] = "";
   char main_script[4200];
   const char *env;
   int i, j, status;

#ifdef _WIN32
   WSADATA wsa;
   if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) {
      fprintf(stderr, "cannot initialize Windows sockets\n");
      return 1;
   }
#else
   signal(SIGPIPE, SIG_IGN);
#endif

   /* find the script folder */
   for (i = 1; i < argc; i++) {
      if (!strcmp(argv[i], "-L") && (i + 1 < argc)) {
         snprintf(script_dir, sizeof(script_dir), "%s", argv[i + 1]);
         break;
      }
   }
   if ((script_dir[0] == '\0') && ((env = getenv("CATALINA_IDE")) != NULL)) {
      snprintf(script_dir, sizeof(script_dir), "%s", env);
   }
   if ((script_dir[0] == '\0') && ((env = getenv("LCCDIR")) != NULL)) {
      snprintf(script_dir, sizeof(script_dir), "%s" PATH_SEP "catalina_ide"
               PATH_SEP "lua", env);
      if (!dir_exists(script_dir)) {
         script_dir[0] = '\0';
      }
   }
   if (script_dir[0] == '\0') {
      snprintf(script_dir, sizeof(script_dir), "lua");
   }
   snprintf(main_script, sizeof(main_script), "%s" PATH_SEP "main.lua",
            script_dir);

   L = luaL_newstate();
   if (L == NULL) {
      fprintf(stderr, "cannot create Lua state\n");
      return 1;
   }
   luaL_openlibs(L);
   luaL_requiref(L, "ide", luaopen_ide, 1);
   lua_pop(L, 1);

   /* let scripts "require" modules from the script folder */
   lua_getglobal(L, "package");
   lua_pushfstring(L, "%s" PATH_SEP "?.lua", script_dir);
   lua_setfield(L, -2, "path");
   lua_pop(L, 1);
   lua_pushstring(L, script_dir);
   lua_setglobal(L, "IDE_SCRIPT_DIR");

   /* arg table, without the -L option */
   lua_newtable(L);
   lua_pushstring(L, argv[0]);
   lua_rawseti(L, -2, 0);
   for (i = 1, j = 1; i < argc; i++) {
      if (!strcmp(argv[i], "-L") && (i + 1 < argc)) {
         i++;
         continue;
      }
      lua_pushstring(L, argv[i]);
      lua_rawseti(L, -2, j++);
   }
   lua_setglobal(L, "arg");

   lua_pushcfunction(L, traceback);
   status = luaL_loadfile(L, main_script);
   if (status == LUA_OK) {
      status = lua_pcall(L, 0, 0, -2);
   }
   if (status != LUA_OK) {
      fprintf(stderr, "catalina_ide_host: %s\n", lua_tostring(L, -1));
      if (status == LUA_ERRFILE) {
         fprintf(stderr, "Use -L <dir> or set CATALINA_IDE to the folder "
                 "that holds main.lua\n");
      }
   }
   lua_close(L);
#ifdef _WIN32
   WSACleanup();
#endif
   return (status == LUA_OK) ? 0 : 1;
}
