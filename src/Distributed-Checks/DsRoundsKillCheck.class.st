"
I kill workers at random moments of a page rank that keeps its data, again and again, and look at each answer and at what is left. The memory for kept partitions is too small for them, so that they are thrown out all the time. The ranks go to files then. The pages with their links do so in a run with an even number, and are computed again in the others.

	uv run checks/spark_rounds.py /tmp/rounds

	(DsRoundsKillCheck on: '/tmp/rounds') killInRuns: 100

The number of a run is the seed of its moments and of its victims. `check: 17` does run 17 alone again.
"
Class {
	#name : 'DsRoundsKillCheck',
	#superclass : 'DsKillCheck',
	#instVars : [
		'directory',
		'keptMemory',
		'expected',
		'partitionsSeen',
		'partitionsOutside',
		'problems'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'instance creation' }
DsRoundsKillCheck class >> on: aDirectory [

	^ self new
		  setDirectory: aDirectory asFileReference;
		  yourself
]

{ #category : 'private' }
DsRoundsKillCheck >> bytesKeptIn: aPool [
	"Ask the workers themselves. Each task waits a little, so that each worker gets one."

	^ ((aPool partition: (1 to: workerCount) into: workerCount) collect: [ :each |
			   50 milliSeconds wait.
			   DsKeptStore allInstances inject: 0 into: [ :sum :store | sum + store bytes ] ]) sum
]

{ #category : 'running' }
DsRoundsKillCheck >> check: seed [

	| pool pids files |
	self seed: seed.
	pool := DsPool new
		        workerCount: workerCount;
		        keptMemory: keptMemory;
		        lossLimit: 1000;
		        start;
		        yourself.
	files := pool directory.
	pids := Dictionary new.
	[
		self run: seed in: pool collecting: pids.
		self lookForKeptIn: pool after: seed.
		self addPidsOf: pool to: pids ] ensure: [ pool stop ].
	self lookFor: pids and: files after: seed
]

{ #category : 'private' }
DsRoundsKillCheck >> countKeptOf: aPool [
	"A partition that nobody has made yet does not count."

	aPool kept do: [ :kept |
			kept isComplete | kept goesToDisk not ifTrue: [
					kept indexes ifNotNil: [ :indexes |
							partitionsSeen := partitionsSeen + indexes size.
							partitionsOutside := partitionsOutside + indexes size - (kept records count: [ :each | each holders isNotEmpty ]) ] ] ]
]

{ #category : 'initialization' }
DsRoundsKillCheck >> initialize [

	super initialize.
	keptMemory := 1024 * 1024.
	partitionsSeen := 0.
	partitionsOutside := 0.
	problems := OrderedCollection new
]

{ #category : 'private' }
DsRoundsKillCheck >> keptDirectoriesOf: aPool [

	^ aPool directory directories select: [ :each | each basename beginsWith: 'kept-' ]
]

{ #category : 'accessing' }
DsRoundsKillCheck >> keptMemory: bytes [
	"How much each worker may keep."

	keptMemory := bytes
]

{ #category : 'private' }
DsRoundsKillCheck >> killIn: aPool collecting: pids [
	"Until somebody ends me. A round takes some tenths of a second."

	[
		(random next * 3000) rounded milliSeconds wait.
		self addPidsOf: aPool to: pids.
		self countKeptOf: aPool.
		DsSystem current kill: ((self pidsOf: aPool) atRandom: random).
		kills := kills + 1 ] repeat
]

{ #category : 'running' }
DsRoundsKillCheck >> killInRuns: count [
	"Answer a text that says what happened in this many runs."

	^ self killInRunsFrom: 1 to: count
]

{ #category : 'running' }
DsRoundsKillCheck >> killInRunsFrom: first to: last [

	| seconds poolsLeft |
	seconds := [ first to: last do: [ :seed | self check: seed ] ] timeToRun asSeconds.
	Smalltalk garbageCollect.
	poolsLeft := DsPool allInstances count: [ :each | each isRunning ].
	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: ('{1} runs in {2} s, {3} workers killed.' format: {
								   (last - first + 1).
								   seconds.
								   kills });
				  lf;
				  nextPutAll: ('{1} of {2} kept partitions were not in memory when a worker was killed.' format: {
								   partitionsOutside.
								   partitionsSeen });
				  lf;
				  nextPutAll: ('{1} wrong answers, {2} runs that left something, {3} pools left.' format: {
								   wrong.
								   filesLeft.
								   poolsLeft }).
			  problems do: [ :each |
					  stream
						  lf;
						  nextPutAll: each ] ]
]

{ #category : 'private' }
DsRoundsKillCheck >> lookFor: pids and: files after: seed [

	| left |
	(self waitAtMost: 10 until: [ (left := self runningOf: pids) isEmpty ]) ifFalse: [
		self note: ('the processes {1} are left' format: { left }) after: seed ].
	files exists ifTrue: [ self note: 'files are left' after: seed ]
]

{ #category : 'private' }
DsRoundsKillCheck >> lookForKeptIn: aPool after: seed [
	"The program has dropped all that it kept."

	| bytes isEmpty |
	isEmpty := self waitAtMost: 10 until: [
			           bytes := self bytesKeptIn: aPool.
			           bytes = 0 and: [ aPool kept isEmpty and: [ (self keptDirectoriesOf: aPool) isEmpty ] ] ].
	isEmpty ifFalse: [
			self
				note: ('kept partitions are left: {1} collections, {2} bytes in memory, the files {3}' format: {
							 aPool kept size.
							 bytes.
							 ((self keptDirectoriesOf: aPool) collect: [ :each | each basename -> (each entries collect: [ :entry | entry basename ]) ]) })
				after: seed ]
]

{ #category : 'private' }
DsRoundsKillCheck >> note: aString after: seed [

	filesLeft := filesLeft + 1.
	problems add: ('Run {1}: {2}' format: {
				 seed.
				 aString })
]

{ #category : 'private' }
DsRoundsKillCheck >> run: seed in: aPool collecting: pids [

	| program killer answer |
	program := (DsPageRank on: directory in: aPool)
		           isWatching: true;
		           goesToDisk: seed even;
		           yourself.
	expected ifNil: [ expected := program expected ].
	killer := [ self killIn: aPool collecting: pids ] forkAt: Processor activePriority + 1 named: 'Kill workers'.
	answer := [
		          [ program answer ]
			          on: Error
			          do: [ :error | error description ] ] ensure: [ killer terminate ].
	answer = expected ifFalse: [
			wrong := wrong + 1.
			self note: 'a wrong answer: ' , (answer printString contractTo: 300) after: seed ]
]

{ #category : 'initialization' }
DsRoundsKillCheck >> setDirectory: aFileReference [

	directory := aFileReference
]
