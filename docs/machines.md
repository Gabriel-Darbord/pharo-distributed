# Several machines

Workers on other machines can join a pool. The pool waits for them on a port
that you choose. Without this, it listens on this machine only.

## What is protected, and what is not

Read this first. **A worker runs the code that it receives, and who knows the
secret can send it some.**

What is protected:

- **All that goes between two machines is encrypted**: tasks, results, code, the
  data that workers exchange, and the [kept partitions](keeping.md) that one worker
  reads from another. It is TLS 1.3 with the cipher
  `TLS_AES_256_GCM_SHA384`, and nothing older or weaker is accepted.
- **Both sides prove who they are**, before either of them reads an object from
  the other. They need only the secret that they share. The secret itself is
  never sent.
- **Nobody can change what goes through the network.** When a byte was changed,
  or a message was repeated or left out, the connection ends and nothing of that
  message is used. The task runs again on another worker.
- What somebody records today stays closed when the secret is found later: each
  connection has keys of its own.
- A connection that fails the proof is closed. `pool refusals` says why, and so
  does the worker.

What is not protected:

- **Who knows the secret can run any code** in your image and in all the
  workers, with the rights of their users. The secret also proves no more than
  that: somebody who has it can pretend to be the pool, or any worker.
- A secret that a person invented can be guessed. Who connects gets enough to try
  secrets on their own computer, without asking the pool again. Each try is made
  slow, but use `DsHandshake newSecret`, which nobody can guess.
- Who sees the network still sees which machines talk, when, and how much.
- The files of the workers are not encrypted on the disk. Only the user who runs the
  worker can read them.
- A pool that has workers on its own machine only encrypts nothing. Its workers prove
  that they know a secret, which the pool makes for itself. They listen on
  `127.0.0.1` only.
- Anybody who reaches the port can open many connections, to keep the pool busy.
- A task can do on the machine of a worker whatever the user of that worker can.

So give the workers a user with few rights, and let only the machines that need it
reach the port.

### Where the encryption comes from

It is OpenSSL, version 3 or 1.1. On macOS, Pharo brings it. On Linux, the library
takes OpenSSL 3 of the system, which the system keeps up to date, or else the one
that Pharo brings. On Windows, Pharo brings it too. If it does not, the library takes
one that was installed. `DsOpenSSL version` says which one it is. When there is none, a
pool that waits for other machines does not start, and the error says what to install.

### Without protection

A pool can do without, for example inside of a VPN that already encrypts. Both
sides have to ask for it by name:

```smalltalk
pool listenUnprotectedOn: '10.0.0.5' port: 7077 secret: secret
```

```sh
pharo --headless my.image distributed-worker --unprotected --host 10.0.0.5 --port 7077 --secret-file secret.txt
```

Then the secret is only checked when a connection opens. Who sees the network can
read everything, and who can change what goes through it can run code. A side that
encrypts and a side that does not refuse each other.

[Measurements](measurements.md) says what encryption costs.

## On the machine of the pool

```smalltalk
secret := DsHandshake newSecret.
'secret.txt' asFileReference writeStreamDo: [ :stream | stream nextPutAll: secret ].

pool := DsPool new
	workerCount: 2;
	listenOn: '192.168.1.10' port: 7077 secret: secret;
	start.
pool waitForWorkers: 4 within: 1 minute
```

The address is one of this machine. `'0.0.0.0'` is all of them. Only IPv4
addresses work. `workerCount: 0` is allowed: then all the workers are on other
machines.

When another program has the port already, the pool does not start. On Windows this is
also so when only one of the two listens on all addresses. There, the
[firewall](windows.md) must let Pharo listen.

The pool and each worker on its machine also open a free port, where the workers of
the other machines read their files. These ports are protected in the same way, and
the other machines must reach them.

Make the file with the secret readable for you only, and copy it to the other
machines with `scp`, for example.

## On the other machines

Save an image that has this library and the code of your tasks, for the same
version of Pharo. Then start one worker for each core:

```sh
pharo --headless my.image distributed-worker --host 192.168.1.10 --port 7077 --secret-file secret.txt
```

- `--unprotected` encrypts nothing: see above.
- `--storage` names the directory for the files of the worker.
- `--data-port` is the port where the other workers read these files. Without it,
  the worker takes a free one. Choose it when a firewall is between the machines:
  every worker must reach that port of every other worker.

The worker tries for a minute to reach the pool. It ends when the pool ends. The
memory of such a worker is that of its virtual machine: limit it with
`--maxOldSpaceSize` before the name of the image.

In a container, give `--init` to `docker run`, so that ended processes go away.

## The same code everywhere

A worker sends a number for each of its packages when it joins, and the pool
compares them with its own. When a package that both have is not the same, the
pool refuses the worker, and `pool refusals` names the package.

The code does not follow by itself: when you change it, the workers of other
machines do not get the change. Save a new image for them.

When a difference does not matter, say which packages count:

```smalltalk
pool comparedPackages: [ :name | name beginsWith: 'MyProject' ]
```

## Files

`linesOf:` and `csv:` are read by the workers, and `writeLinesTo:` is written by
them. The path must be the same place for all the machines: a shared disk, or
[HDFS](hadoop.md). What the workers write for each other needs no shared disk.
