#!/usr/bin/env python3
import os, pty, select, sys, time, signal

log = open('/var/log/bt-agent-pty.log', 'ab', buffering=0)
master, slave = pty.openpty()
pid = os.fork()
if pid == 0:
    os.setsid()
    os.dup2(slave, 0)
    os.dup2(slave, 1)
    os.dup2(slave, 2)
    os.close(master)
    os.close(slave)
    os.execvp('bt-agent', ['bt-agent', '-c', 'NoInputNoOutput'])
os.close(slave)
log.write(('=== started pid %d at %s ===\n' % (pid, time.ctime())).encode())
buf = b''
while True:
    r, _, _ = select.select([master], [], [], 30)
    if r:
        try:
            data = os.read(master, 4096)
        except OSError:
            break
        if not data:
            break
        log.write(data)
        buf += data
        low = buf.lower()
        if b'(yes/no)' in low:
            os.write(master, b'yes\n')
            log.write(b'>>> auto-answered yes\n')
            buf = b''
        elif b'pin' in low and b':' in low:
            os.write(master, b'0000\n')
            log.write(b'>>> auto-answered 0000\n')
            buf = b''
        if len(buf) > 4096:
            buf = buf[-1024:]
    try:
        wpid, status = os.waitpid(pid, os.WNOHANG)
        if wpid == pid:
            log.write(('=== child exited status %s at %s ===\n' % (status, time.ctime())).encode())
            break
    except ChildProcessError:
        break
log.close()
