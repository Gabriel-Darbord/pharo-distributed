"
I am what a DsPool knows of one worker: its connection, its state, the attempt it runs, and when it was last heard.

My states:
- starting: its process was started, and it has not connected yet;
- idle and busy: it waits for a task, or runs one;
- gone: its connection has ended, or it was given up.

Only the dispatcher of the pool changes me. A process of mine reads what the worker sends and tells the pool, and another one sends, so that a worker that does not read holds up nobody.
"
Class {
	#name : 'DsWorkerProxy',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'name',
		'process',
		'state',
		'receiving',
		'sending',
		'outbox',
		'reader',
		'writer',
		'attempt',
		'lastHeard',
		'description',
		'memory',
		'programs',
		'isOutdated',
		'taskCount',
		'peakMemory',
		'mustCompare',
		'idleSince'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'instance creation' }
DsWorkerProxy class >> pool: aPool name: aString process: aProcessOrNil [
	"The process is nil for a worker that someone started on another machine."

	^ self new
		  setPool: aPool name: aString process: aProcessOrNil;
		  yourself
]

{ #category : 'accessing' }
DsWorkerProxy >> attempt [

	^ attempt
]

{ #category : 'connecting' }
DsWorkerProxy >> connect: aConnection as: aRole [
	"The worker opens two connections. When both are there, start to read and to send."

	aRole = 'send'
		ifTrue: [ receiving := aConnection ]
		ifFalse: [ sending := aConnection ].
	(receiving isNil or: [ sending isNil ]) ifTrue: [ ^ self ].
	outbox := AtomicSharedQueue new.
	reader := [ self read ] forkAt: Processor lowIOPriority named: 'Reader of ' , name.
	writer := [ self write ] forkAt: Processor lowIOPriority named: 'Writer to ' , name
]

{ #category : 'accessing' }
DsWorkerProxy >> descriptionAt: aKey [

	^ description at: aKey ifAbsent: [ nil ]
]

{ #category : 'tasks' }
DsWorkerProxy >> endAttempt [

	(attempt task isNear: self) ifTrue: [ idleSince := Time millisecondClockValue ].
	attempt := nil.
	taskCount := taskCount + 1.
	self isGone ifFalse: [ state := #idle ]
]

{ #category : 'tasks' }
DsWorkerProxy >> forgetProgram: aProgram [

	programs remove: aProgram id ifAbsent: [ ^ self ].
	self send: #forget id: aProgram id
]

{ #category : 'time' }
DsWorkerProxy >> forgive: seconds [
	"This image did nothing for that long: the worker may have spoken, and nobody listened."

	lastHeard := lastHeard + (seconds * 1000) truncated.
	attempt ifNotNil: [ attempt forgive: seconds ]
]

{ #category : 'ending' }
DsWorkerProxy >> giveUp [
	"End the worker and all I hold of it."

	state := #gone.
	process ifNotNil: [ process kill ].
	{
		reader.
		writer } do: [ :each | each ifNotNil: [ each == Processor activeProcess ifFalse: [ each terminate ] ] ].
	{
		receiving.
		sending } do: [ :each | each ifNotNil: [ each close ] ]
]

{ #category : 'testing' }
DsWorkerProxy >> hasEnded [
	"Of a worker of another machine, only the network tells."

	^ process isNotNil and: [ process isRunning not ]
]

{ #category : 'testing' }
DsWorkerProxy >> isCopy [
	"Whether the worker was started from a copy of this image."

	^ self isLocal and: [ (description includesKey: #packages) not ]
]

{ #category : 'testing' }
DsWorkerProxy >> isFree [
	"Whether a task can be given to it."

	^ self isIdle and: [ isOutdated not and: [ mustCompare not ] ]
]

{ #category : 'testing' }
DsWorkerProxy >> isGone [

	^ state = #gone
]

{ #category : 'testing' }
DsWorkerProxy >> isIdle [

	^ state = #idle
]

{ #category : 'testing' }
DsWorkerProxy >> isLocal [

	^ process isNotNil
]

{ #category : 'testing' }
DsWorkerProxy >> isOutdated [
	"Whether code of this image has changed since the worker started from its copy."

	^ isOutdated
]

{ #category : 'testing' }
DsWorkerProxy >> isOutdated: aBoolean [

	isOutdated := aBoolean
]

{ #category : 'testing' }
DsWorkerProxy >> isStarting [

	^ state = #starting
]

{ #category : 'accessing' }
DsWorkerProxy >> keptPlace [
	"What a DsMemoryPart says of the one who has it."

	^ {
		  self storage.
		  name }
]

{ #category : 'accessing' }
DsWorkerProxy >> lastWords [
	"What the worker printed at the end, for who wants to know why it is gone."

	^ process ifNil: [ '' ] ifNotNil: [ process logText trim ]
]

{ #category : 'accessing' }
DsWorkerProxy >> memory [
	"The bytes of the memory for objects of the worker, as it last said."

	^ memory
]

{ #category : 'testing' }
DsWorkerProxy >> mustCompare [
	"Whether nobody has looked yet if the worker has the code that this image has now."

	^ mustCompare
]

{ #category : 'testing' }
DsWorkerProxy >> mustCompare: aBoolean [

	mustCompare := aBoolean
]

{ #category : 'accessing' }
DsWorkerProxy >> name [

	^ name
]

{ #category : 'tasks' }
DsWorkerProxy >> needProgram: aProgram [

	(programs includes: aProgram id) ifTrue: [ ^ self ].
	programs add: aProgram id.
	self send: #program id: aProgram id bytes: aProgram bytes
]

{ #category : 'accessing' }
DsWorkerProxy >> peakMemory [

	^ peakMemory
]

{ #category : 'accessing' }
DsWorkerProxy >> place [
	"The address and the port where others read what the worker wrote, or nil: it tells the port when both its connections are there. Without an address it is on this machine: each worker knows how to reach it."

	^ (self descriptionAt: #dataPort) ifNotNil: [ :port |
			  | address |
			  address := (self isLocal or: [ receiving remoteAddress first = 127 ]) ifFalse: [ receiving remoteAddress ].
			  {
				  address.
				  port } ]
]

{ #category : 'accessing' }
DsWorkerProxy >> placeText [
	"The place for people, or nil."

	^ self place ifNotNil: [ :place |
			  '{1}:{2}' format: {
					  (place first ifNil: [ 'this machine' ] ifNotNil: [ :address | NetNameResolver stringFromAddress: address ]).
					  place second } ]
]

{ #category : 'printing' }
DsWorkerProxy >> printOn: aStream [

	aStream
		nextPutAll: name;
		nextPutAll: ' (';
		nextPutAll: state.
	process ifNotNil: [
			aStream
				nextPutAll: ', process ';
				print: process pid ].
	aStream nextPut: $)
]

{ #category : 'accessing' }
DsWorkerProxy >> process [

	^ process
]

{ #category : 'ending' }
DsWorkerProxy >> quit [
	"Ask the worker to end. It does when it is idle, or at its next look at the network when it runs a task."

	self send: #quit id: 0
]

{ #category : 'private' }
DsWorkerProxy >> read [

	[ [ self received: receiving nextFrame ] repeat ]
		on: Error
		do: [ :error | pool dispatch: [ pool worker: self isLostBecause: error messageText asString ] ]
]

{ #category : 'connecting' }
DsWorkerProxy >> ready: aDictionary [
	"A worker that is not a copy of this image tells what code it has."

	description := aDictionary.
	mustCompare := description includesKey: #packages.
	idleSince := Time millisecondClockValue.
	state := #idle
]

{ #category : 'private' }
DsWorkerProxy >> received: aFrame [

	lastHeard := Time millisecondClockValue.
	aFrame kind = #beat
		ifTrue: [ self rememberMemory: aFrame object first ]
		ifFalse: [ pool dispatch: [ pool worker: self sent: aFrame ] ]
]

{ #category : 'ending' }
DsWorkerProxy >> refuse: aReason [
	"Tell the worker why, and give it a moment to read it."

	self send: #quit id: 0 bytes: aReason utf8Encoded.
	state := #gone.
	[
		1 second wait.
		self giveUp ] forkAt: Processor lowIOPriority named: 'End of ' , name
]

{ #category : 'private' }
DsWorkerProxy >> rememberMemory: bytes [

	memory := bytes.
	peakMemory := peakMemory max: bytes
]

{ #category : 'tasks' }
DsWorkerProxy >> run: anAttempt [

	attempt := anAttempt.
	state := #busy.
	anAttempt task program ifNotNil: [ :program | self needProgram: program ].
	self send: #task id: anAttempt id bytes: anAttempt task bytes
]

{ #category : 'time' }
DsWorkerProxy >> secondsIdle [
	"How long ago I had a task of my own. One that I took from a worker that has its data does not count: I may take the next one at once."

	^ Time millisecondClockValue - idleSince / 1000.0
]

{ #category : 'time' }
DsWorkerProxy >> secondsOfSilence [

	^ Time millisecondClockValue - lastHeard / 1000.0
]

{ #category : 'sending' }
DsWorkerProxy >> send: aKind id: anInteger [

	self send: aKind id: anInteger bytes: #[  ]
]

{ #category : 'sending' }
DsWorkerProxy >> send: aKind id: anInteger bytes: aByteArray [
	"Leave it to the process that sends, and go on."

	outbox ifNotNil: [ outbox nextPut: [ :connection | connection send: aKind id: anInteger bytes: aByteArray ] ]
]

{ #category : 'initialization' }
DsWorkerProxy >> setPool: aPool name: aString process: aProcessOrNil [

	pool := aPool.
	name := aString.
	process := aProcessOrNil.
	state := #starting.
	lastHeard := Time millisecondClockValue.
	description := Dictionary new.
	programs := Set new.
	isOutdated := false.
	mustCompare := false.
	taskCount := 0.
	memory := 0.
	peakMemory := 0
]

{ #category : 'accessing' }
DsWorkerProxy >> state [

	^ state
]

{ #category : 'accessing' }
DsWorkerProxy >> storage [

	^ self descriptionAt: #storage
]

{ #category : 'accessing' }
DsWorkerProxy >> taskCount [
	"How many tasks the worker has ended."

	^ taskCount
]

{ #category : 'private' }
DsWorkerProxy >> write [

	[ [ outbox next value: sending ] repeat ]
		on: Error
		do: [ :error | pool dispatch: [ pool worker: self isLostBecause: error messageText asString ] ]
]
