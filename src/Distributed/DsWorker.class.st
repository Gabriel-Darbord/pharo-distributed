"
I am a worker, in its own image. I connect to the pool, say what I am, and run one task at a time until the pool says to stop or is gone. The pool starts me: see DsLauncher for this machine, and `docs/machines.md` for others.

Three processes share the work. One reads what the pool sends, and is free while a task runs, so that the pool can cancel it. One sends a beat each second, with the memory in use, from which the pool knows that I do not hang. One runs the task, with a lower priority than both.

When the pool is gone I end, whatever the task does. If its image has ended too, I remove the directory of the pool.
"
Class {
	#name : 'DsWorker',
	#superclass : 'Object',
	#instVars : [
		'configuration',
		'connection',
		'programs',
		'current',
		'taskProcess',
		'lastHeard',
		'memory',
		'fetcher',
		'dataServer',
		'handshake',
		'keptStore',
		'reporting'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'accessing' }
DsWorker class >> commandName [
	"The name of the command that makes an image a worker."

	^ 'distributed-worker'
]

{ #category : 'instance creation' }
DsWorker class >> configuration: aDictionary [
	"The keys: host, port and secret of the pool, name of this worker, and storage, the directory where it writes.
	These may be absent: encrypts, false when what goes to the pool is not encrypted, for a pool of this machine; isCopy, whether the image is a copy of that of the pool; patience, the seconds to try until the pool is there; dataAddress, dataPort, dataSecret and dataEncrypts, for the workers that read what this one wrote."

	^ self new
		  setConfiguration: aDictionary;
		  yourself
]

{ #category : 'starting' }
DsWorker class >> join: aHost port: aPort secret: aSecret in: aDirectory dataPort: anInteger [
	"Work for a pool of another machine, until it ends. What I write goes to a new directory in this one, which I remove. The other workers read it through the port for data, or through a free one when it is 0. All that goes between the machines is encrypted."

	self
		join: aHost
		port: aPort
		secret: aSecret
		in: aDirectory
		dataPort: anInteger
		encrypts: true
]

{ #category : 'private' }
DsWorker class >> join: aHost port: aPort secret: aSecret in: aDirectory dataPort: anInteger encrypts: aBoolean [

	| storage |
	storage := DsPoolDirectory createIn: aDirectory.
	[
		(self configuration: {
				 (#host -> aHost).
				 (#port -> aPort).
				 (#secret -> aSecret).
				 (#encrypts -> aBoolean).
				 (#name -> self nameForJoining).
				 (#storage -> storage fullName).
				 (#dataAddress -> #[ 0 0 0 0 ]).
				 (#dataPort -> anInteger).
				 (#dataSecret -> aSecret).
				 (#dataEncrypts -> aBoolean).
				 (#patience -> 60) } asDictionary) run ] ensure: [ DsSystem current removeWithOpenFiles: storage ]
]

{ #category : 'starting' }
DsWorker class >> joinUnprotected: aHost port: aPort secret: aSecret in: aDirectory dataPort: anInteger [
	"Work for a pool that was told to wait with #listenUnprotectedOn:port:secret:. Nothing is encrypted."

	self
		join: aHost
		port: aPort
		secret: aSecret
		in: aDirectory
		dataPort: anInteger
		encrypts: false
]

{ #category : 'starting' }
DsWorker class >> nameForJoining [
	"The name of the machine, for people, and something that no other worker has."

	^ '{1}-{2}-{3}' format: {
			  (NetNameResolver localHostName copyUpTo: $.).
			  DsSystem current processId.
			  (DsHandshake randomBytes: 3) hex }
]

{ #category : 'logging' }
DsWorker class >> print: anException [
	"Print the exception and its stack where the output of this process goes: the log of the worker."

	| stream |
	stream := VTermOutputDriver stderr.
	(DsRemoteError describe: anException upTo: nil) allButLast do: [ :each |
			stream
				nextPutAll: each;
				lf ].
	stream flush
]

{ #category : 'starting' }
DsWorker class >> startFromArguments: aCollection [
	"For a copy of an image, which does not read its command line in the usual way."

	| option |
	option := aCollection indexOf: '--configuration'.
	self startFromFile: (aCollection at: option + 1) asFileReference
]

{ #category : 'starting' }
DsWorker class >> startFromFile: aFileReference [
	"For a worker that a pool started. The file holds the secret: it is read once and removed."

	| configuration |
	configuration := aFileReference readStreamDo: [ :stream | STON fromStream: stream ].
	DsSystem current insist: [ aFileReference ensureDelete ].
	(self configuration: configuration) run
]

{ #category : 'private - tasks' }
DsWorker >> answer: aFrame [
	"Run the task and send what it answers. A task that ends its own process answers nothing, which is a failure too."

	| hasAnswered |
	hasAnswered := false.
	[
		self runTask: aFrame.
		hasAnswered := true ] ensure: [ hasAnswered ifFalse: [ self taskEndedItself: aFrame id ] ]
]

{ #category : 'private - pool' }
DsWorker >> beat [
	"Answer whether the pool still speaks."

	connection send: #beat id: (current ifNil: [ 0 ]) object: { self memorySize }.
	^ Time millisecondClockValue - lastHeard < 120000
]

{ #category : 'private - tasks' }
DsWorker >> cancel: id [
	"The blocks that the task gave to #ensure: run first. When they take too long the pool ends this image."

	| process |
	current = id ifFalse: [ ^ self ].
	process := taskProcess.
	[
		DsRun terminate: process.
		self end: id with: #cancelled bytes: #[  ] ] forkAt: Processor userInterruptPriority named: 'Cancelling of a task'
]

{ #category : 'private - tasks' }
DsWorker >> causeOf: anException [

	^ (anException isKindOf: UnhandledException)
		  ifTrue: [ anException exception ]
		  ifFalse: [ anException ]
]

{ #category : 'private - pool' }
DsWorker >> connectAs: aRole [

	| result |
	result := self openConnection.
	self handshake join: result as: aRole name: self name.
	^ result
]

{ #category : 'private - pool' }
DsWorker >> dataHost [
	"The name for me of the machine of the pool, when I ask one of its workers for data."

	^ configuration at: #dataHost ifAbsent: [ configuration at: #host ]
]

{ #category : 'private - pool' }
DsWorker >> description [

	| result |
	result := {
		          (#processId -> DsSystem current processId).
		          (#pharo -> SystemVersion current major).
		          (#memory -> self memorySize).
		          (#storage -> self storage fullName) } asDictionary.
	dataServer ifNotNil: [ result at: #dataPort put: dataServer port ].
	(configuration at: #isCopy ifAbsent: [ false ]) ifFalse: [ result at: #packages put: DsCodePrints ofThisImage prints ].
	^ result
]

{ #category : 'private - pool' }
DsWorker >> discardKeptFile: aPath [

	keptStore discardFile: aPath.
	current ifNil: [ keptStore taskEnded ]
]

{ #category : 'private - pool' }
DsWorker >> dropKept: id [
	"No task can begin meanwhile: the process that reads starts them, and runs me."

	keptStore drop: id.
	current ifNil: [ keptStore taskEnded ]
]

{ #category : 'private - tasks' }
DsWorker >> end: id with: aKind bytes: aByteArray [
	"An answer goes once: the task may have been cancelled, or failed in a process that it started. And it goes as a whole, also when the task is cancelled meanwhile: nobody else would send one. What I keep since the last answer goes first, so that the pool knows it when it gives the next tasks."

	DsUndisturbed value: [
			current = id ifTrue: [
					current := nil.
					taskProcess := nil.
					keptStore taskEnded.
					self sendKept.
					[ connection send: aKind id: id bytes: aByteArray ]
						on: ConnectionClosed
						do: [ :error | "The process that reads knows it too" ] ] ]
]

{ #category : 'private - tasks' }
DsWorker >> fail: id with: anException [
	"Send what can be told of an exception. What it tells besides its text may not be sendable itself."

	| description |
	description := DsRemoteError describe: anException upTo: #runTask:.
	self end: id with: #failure bytes: ([ DsSerializer bytesOf: description ]
			 on: DsNotSendable
			 do: [ :error | DsSerializer bytesOf: (description first: 3) , { nil } ])
]

{ #category : 'private - pool' }
DsWorker >> handle: aFrame [

	aFrame kind = #task ifTrue: [ ^ self startTask: aFrame ].
	aFrame kind = #cancel ifTrue: [ ^ self cancel: aFrame id ].
	aFrame kind = #program ifTrue: [ ^ programs at: aFrame id put: aFrame ].
	aFrame kind = #forget ifTrue: [ ^ programs removeKey: aFrame id ifAbsent: [ ] ].
	aFrame kind = #places ifTrue: [ ^ self places: aFrame object ].
	aFrame kind = #drop ifTrue: [ ^ self dropKept: aFrame id ].
	aFrame kind = #discard ifTrue: [ ^ self discardKeptFile: aFrame bytes utf8Decoded ].
	aFrame kind = #limit ifTrue: [ ^ self keptMemory: aFrame object first ].
	aFrame kind = #clean ifTrue: [ ^ self remove: aFrame bytes utf8Decoded ]
]

{ #category : 'private - pool' }
DsWorker >> handshake [

	^ handshake ifNil: [
		  handshake := DsHandshake secret: (configuration at: #secret) encrypts: (configuration at: #encrypts ifAbsent: [ true ]) ]
]

{ #category : 'private - pool' }
DsWorker >> keptMemory: bytesOrNil [
	"The next task finds the new limit. To put away what is over it may take a while, and I go on reading meanwhile."

	keptStore limit: bytesOrNil.
	[
		keptStore putAwayWhatIsOver.
		self sendKept ] forkAt: Processor userSchedulingPriority named: 'Putting away what is kept'
]

{ #category : 'private - pool' }
DsWorker >> leave [

	self leaveTask.
	fetcher ifNotNil: [ fetcher close ].
	dataServer ifNotNil: [ dataServer stop ]
]

{ #category : 'private - tasks' }
DsWorker >> leaveTask [
	"I end, and nobody waits for the task any more, nor for an error in a process that it started. Its own blocks for the end do not run: they could take any time."

	current := nil.
	taskProcess ifNotNil: [ :process | DsRun suspend: process ]
]

{ #category : 'accessing' }
DsWorker >> memory [
	"Answer the DsMemory of this image. It is made once: what the image held before the first task is no task's."

	^ memory ifNil: [ memory := DsMemory new ]
]

{ #category : 'accessing' }
DsWorker >> memorySize [
	"The bytes of all the memory for objects."

	^ Smalltalk vm parameterAt: 3
]

{ #category : 'accessing' }
DsWorker >> name [

	^ configuration at: #name
]

{ #category : 'operations' }
DsWorker >> newRunIn: aDirectoryName [
	"Answer a DsRun that writes in this directory of my storage."

	^ (DsRun directory: self storage / aDirectoryName memory: self memory)
		  storage: self storage fullName;
		  fetcher: fetcher;
		  keptStore: keptStore;
		  yourself
]

{ #category : 'private - pool' }
DsWorker >> openConnection [
	"The pool may start after me."

	| end |
	end := Time millisecondClockValue + ((configuration at: #patience ifAbsent: [ 0 ]) * 1000).
	[
		[ ^ DsConnection to: (configuration at: #host) port: (configuration at: #port) timeout: 10 ]
			on: NetworkError
			do: [ :error | Time millisecondClockValue > end ifTrue: [ error pass ] ].
		1 second wait ] repeat
]

{ #category : 'private - pool' }
DsWorker >> places: aDictionary [

	fetcher ifNotNil: [ fetcher places: aDictionary poolHost: self dataHost ]
]

{ #category : 'private - pool' }
DsWorker >> poolHasEnded [
	"The number of its process tells it at once. The port tells it too: on Unix a process that nobody waits for keeps its number. On Windows a refused connection takes its whole time limit."

	^ (DsPoolDirectory isAbandoned: self storage) or: [ self poolListens not ]
]

{ #category : 'private - pool' }
DsWorker >> poolIsGone [
	"The connection has ended. When nobody listens any more the image of the pool has ended without cleaning up, and I do it."

	self leaveTask.
	self poolHasEnded ifFalse: [ ^ self ].
	(DsSystem current groupOf: self storage) endOthers ifTrue: [ DsSystem current removeWithOpenFiles: self storage ]
]

{ #category : 'private - pool' }
DsWorker >> poolListens [

	^ [
		  (DsConnection to: (configuration at: #host) port: (configuration at: #port) timeout: 5) close.
		  true ]
		  on: NetworkError
		  do: [ :error | false ]
]

{ #category : 'private - tasks' }
DsWorker >> process: aProcess failedWith: anException [
	"A process that the task started has an error that nobody handles."

	| id process |
	id := current ifNil: [ ^ self ].
	process := taskProcess.
	self fail: id with: anException.
	process ifNotNil: [ DsRun terminate: process ]
]

{ #category : 'accessing' }
DsWorker >> programAt: anInteger [
	"Answer the object that the pool sent for several tasks. It is read from its bytes when a task first asks for it."

	| program |
	program := programs at: anInteger ifAbsent: [ DsError signal: 'The worker never got what the task needs' ].
	(program isKindOf: DsFrame) ifTrue: [
			program := program object.
			programs at: anInteger put: program ].
	^ program
]

{ #category : 'private - pool' }
DsWorker >> readFrames [

	| frame |
	[
		frame := connection nextFrame.
		lastHeard := Time millisecondClockValue.
		frame kind = #quit ] whileFalse: [ self handle: frame ].
	frame bytes ifNotEmpty: [ :reason | DsRefused signal: reason utf8Decoded ]
]

{ #category : 'private - pool' }
DsWorker >> remove: aDirectoryName [
	"The files of a job that has ended."

	[ (self storage / aDirectoryName) ensureDeleteAll ]
		on: Error
		do: [ :error | "A task that was cancelled still writes: the rest goes with my storage" ]
]

{ #category : 'running' }
DsWorker >> run [
	"Answer when the pool said to stop, or is gone. Signal DsRefused when it does not want me, and DsTlsFailure when somebody changed what it sent."

	| description |
	(DsWorkerErrorHandler on: self) install.
	DsRun reset.
	DsSocketPoller new start.
	self startDataServer.
	description := self description.
	connection := (self connectAs: 'receive') sendingOn: (self connectAs: 'send').
	connection send: #ready id: 0 object: description.
	self startBeating.
	[
		[ self readFrames ]
			on: ConnectionClosed
			do: [ :error |
					self poolIsGone.
					(error isKindOf: DsTlsFailure) ifTrue: [ error pass ] ] ] ensure: [ self leave ]
]

{ #category : 'private - tasks' }
DsWorker >> runTask: aFrame [

	[
		| bytes |
		bytes := DsSerializer bytesOf: (aFrame object runOn: self).
		self end: aFrame id with: #result bytes: bytes ]
		on: UnhandledException , OutOfMemory
		do: [ :unhandled | self fail: aFrame id with: (self causeOf: unhandled) ]
]

{ #category : 'private - pool' }
DsWorker >> sendKept [
	"Tell the pool what has changed in what I keep. One process at a time, so that the pool gets the changes in their order."

	reporting critical: [
			[ keptStore takeChanges ifNotEmpty: [ :changes | connection send: #kept id: 0 object: changes ] ]
				on: ConnectionClosed
				do: [ :error | "The process that reads knows it too" ] ]
]

{ #category : 'initialization' }
DsWorker >> setConfiguration: aDictionary [

	configuration := aDictionary.
	programs := Dictionary new.
	reporting := DsLock new.
	keptStore := DsKeptStore
		             directory: self storage
		             holder: {
				             self storage fullName.
				             self name }
		             memory: [ self memory ]
]

{ #category : 'private - pool' }
DsWorker >> startBeating [
	"Say each second that I am there and which task runs. A pool of another machine that sends nothing for long is gone: the network may never tell."

	lastHeard := Time millisecondClockValue.
	[
		[
			[ self beat ] whileTrue: [ 1 second wait ].
			connection close ]
			on: ConnectionClosed
			do: [ :error | "The process that reads knows it too" ] ] forkAt: Processor highIOPriority named: 'Beats of a worker'
]

{ #category : 'private - pool' }
DsWorker >> startDataServer [
	"The other workers read through it what I keep in memory, and those of other machines my files."

	| secret dataHandshake |
	secret := configuration at: #dataSecret ifAbsent: [ ^ self ].
	dataHandshake := DsHandshake secret: secret encrypts: (configuration at: #dataEncrypts ifAbsent: [ true ]).
	fetcher := DsDataFetcher handshake: dataHandshake name: self name.
	dataServer := DsDataServer
		              storage: self storage
		              address: (configuration at: #dataAddress)
		              port: (configuration at: #dataPort)
		              handshake: dataHandshake.
	dataServer keptStore: keptStore
]

{ #category : 'private - tasks' }
DsWorker >> startTask: aFrame [

	current := aFrame id.
	taskProcess := [ self answer: aFrame ] newProcess.
	taskProcess
		name: 'Task of a worker';
		priority: Processor userSchedulingPriority;
		resume
]

{ #category : 'accessing' }
DsWorker >> storage [

	^ (configuration at: #storage) asFileReference
]

{ #category : 'private - tasks' }
DsWorker >> taskEndedItself: id [

	self end: id with: #failure bytes: (DsSerializer bytesOf: { 'DsError'. 'The task ended its process without an answer'.
	 ''. nil })
]
