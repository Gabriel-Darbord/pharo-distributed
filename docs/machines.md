# Several machines

Workers on other machines can join a pool. The pool waits for them on a port
that you choose. Without this, it listens on this machine only.

## What is protected, and what is not

Read this first. **A worker runs the code that it receives.**

What is protected:

- The pool and the worker prove to each other that they know the same secret.
  They do it before either of them reads an object from the other. The secret
  itself is never sent. Workers do the same before they read each other's files.
- A connection that fails this proof is closed. `pool refusals` says why.

What is not protected:

- **Nothing is encrypted.** Who can see the network can read your data and your
  code.
- **Nothing is signed after the proof.** Who can change what goes through the
  network can put other data, or other code, in an open connection.
- **Who knows the secret can run any code** in your image and in all the
  workers, with the rights of their users.
- A task can do on the machine of a worker whatever the user of that worker can.

So use a private network, a VPN or an SSH tunnel, and never open the port to the
internet. Give the workers a user with few rights.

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

Make the file with the secret readable for you only, and copy it to the other
machines with `scp`, for example.

## On the other machines

Save an image that has this library and the code of your tasks, for the same
version of Pharo. Then start one worker for each core:

```sh
pharo --headless my.image distributed-worker --host 192.168.1.10 --port 7077 --secret-file secret.txt
```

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
