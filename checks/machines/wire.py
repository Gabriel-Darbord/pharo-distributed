"""Somebody on the network between two machines. Used by wire.sh.

    wire.py relay LISTEN HOST PORT ACTION   pass on the records of TLS, and do ACTION once
    wire.py replay HOST PORT FILE           send again what a worker sent, byte for byte
    wire.py plain HOST PORT                 connect without TLS

ACTION is one of:

    keep-FILE      change nothing, and keep what the first connection sends in FILE
    flip-join      change one byte of the first encrypted record that the pool sends
    flip-task      change one byte of a task
    repeat-join    send the first encrypted record of the pool twice
    repeat-task    send a record of a task twice
    drop-task      leave out a record of a task
"""

import socket
import sys
import threading

ENCRYPTED = 23
LARGE = 10_000


def read(sock, size):
    data = b""
    while len(data) < size:
        some = sock.recv(size - len(data))
        if not some:
            raise ConnectionError("closed")
        data += some
    return data


class Relay:
    def __init__(self, action):
        self.action, _, self.where = action.partition("-")
        self.is_done = False
        self.lock = threading.Lock()

    def is_target(self, record):
        if record[0] != ENCRYPTED:
            return False
        return self.where == "join" or len(record) > LARGE

    def changed(self, record):
        """Answer the records to send in the place of this one from the pool."""
        with self.lock:
            if self.action == "keep" or self.is_done or not self.is_target(record):
                return [record]
            self.is_done = True
        print(f"{self.action}: a record of {len(record)} bytes", flush=True)
        if self.action == "repeat":
            return [record, record]
        if self.action == "drop":
            return []
        middle = len(record) // 2
        return [record[:middle] + bytes([record[middle] ^ 1]) + record[middle + 1 :]]

    def kept(self, record):
        """Remember what a worker sent."""
        with open(self.where, "ab") as file:
            file.write(record)
        return [record]

    def pass_on(self, source, target, change):
        try:
            while True:
                header = read(source, 5)
                record = header + read(source, int.from_bytes(header[3:], "big"))
                for each in change(record):
                    target.sendall(each)
        except OSError:
            pass
        finally:
            for each in (source, target):
                try:
                    each.shutdown(socket.SHUT_RDWR)
                except OSError:
                    pass

    def run(self, port, target):
        listening = socket.create_server(("0.0.0.0", port))
        print("ready", flush=True)
        is_first = True
        while True:
            worker, _ = listening.accept()
            pool = socket.create_connection(target)
            keep = self.kept if self.action == "keep" and is_first else lambda record: [record]
            is_first = False
            for arguments in ((worker, pool, keep), (pool, worker, self.changed)):
                threading.Thread(target=self.pass_on, args=arguments, daemon=True).start()


def answer_to(target, data):
    """Send the data and tell what comes back until the pool closes."""
    with socket.create_connection(target) as sock:
        sock.settimeout(20)
        sock.sendall(data)
        got = b""
        try:
            while some := sock.recv(65536):
                got += some
        except ConnectionResetError:
            pass
        print(f"the pool closed the connection after {len(got)} bytes")


def main(command, *arguments):
    if command == "relay":
        listen, host, port, action = arguments
        Relay(action).run(int(listen), (host, int(port)))
    elif command == "replay":
        host, port, path = arguments
        with open(path, "rb") as file:
            answer_to((host, int(port)), file.read())
    elif command == "plain":
        host, port = arguments
        answer_to((host, int(port)), b"\0" * 200)
    else:
        sys.exit(__doc__)


main(*sys.argv[1:])
