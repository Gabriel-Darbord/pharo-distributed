"
I stop processes at random moments while they use a pool whose workers join with TLS, and look at each answer that comes.

	DsStopCheck new run: 10

In each round, some processes ask the same pool at the same time, again and again. Each one sends small tasks and long texts, exchanges, sorts, keeps and saves results and writes files. Most of the time it gets a time limit that is too short, or it is terminated. Else it waits for its answer, which must be that of a plain loop. Then every case must still give its answer, and the files of the jobs that are over must go. The pool is stopped by a process that is stopped itself, and nothing may be left: no process that waits, no worker and no file. At last, a pool of this machine is stopped while it starts.

I answer a text with what I counted. It ends with the first things that were wrong, if there are any. With #seed: the choices are the same again, but the moments are not: they depend on the machine.
"
Class {
	#name : 'DsStopCheck',
	#superclass : 'Object',
	#instVars : [
		'random',
		'workerCount',
		'userCount',
		'seconds',
		'patience',
		'cases',
		'directory',
		'secret',
		'processes',
		'pool',
		'shared',
		'answers',
		'stops',
		'wrong',
		'waiting',
		'left',
		'results',
		'writeCount'
	],
	#category : 'Distributed-Checks-Failures',
	#package : 'Distributed-Checks',
	#tag : 'Failures'
}

{ #category : 'answers' }
DsStopCheck >> answer: aCase [

	self check: (self valueOf: aCase) of: aCase
]

{ #category : 'answers' }
DsStopCheck >> check: anAnswer of: aCase [

	answers := answers + 1.
	anAnswer = aCase value ifFalse: [
			wrong add: ('{1} in the place of {2}' format: {
						 (anAnswer printString contractTo: 300).
						 (aCase value printString contractTo: 60) }) ]
]

{ #category : 'answers' }
DsStopCheck >> checkFiles [
	"All the files of a collection are there, or none."

	(results directories collect: [ :each | each files size ])
		reject: [ :count | count = 0 or: [ count = self fileCount ] ]
		thenDo: [ :count |
				wrong add: ('{1} of {2} files' format: {
							 count.
							 self fileCount }) ]
]

{ #category : 'workers' }
DsStopCheck >> checkLeftovers [
	"Whoever was stopped leaves nothing, although the pool goes on. What nobody holds any more goes with the garbage."

	| remaining |
	self
		waitUntil: [
				Smalltalk garbageCollect.
				(remaining := self leftovers) isEmpty ]
		before: Time millisecondClockValue + 20000.
	left := left + remaining size
]

{ #category : 'workers' }
DsStopCheck >> close [
	"The workers end by themselves when their pool ends."

	self waitUntil: [ processes noneSatisfy: [ :each | each isRunning ] ] before: Time millisecondClockValue + 20000.
	left := left + (processes count: [ :each | each isRunning ]).
	processes do: [ :each | each kill ].
	self removeDirectory.
	self remove: results
]

{ #category : 'waiting' }
DsStopCheck >> evaluateTogether: blocks [
	"Each block in a process of its own. Those that do not end in time wait for ever."

	| running end |
	running := blocks collect: [ :each | each fork ].
	end := Time millisecondClockValue + (seconds + patience * 1000).
	self waitUntil: [ running allSatisfy: [ :each | each isTerminated ] ] before: end.
	running reject: [ :each | each isTerminated ] thenDo: [ :each |
			waiting := waiting + 1.
			[ each terminate ] fork ]
]

{ #category : 'cases' }
DsStopCheck >> fileCount [

	^ 4
]

{ #category : 'initialization' }
DsStopCheck >> initialize [

	super initialize.
	random := Random new.
	workerCount := 3.
	userCount := 16.
	seconds := 5.
	patience := 60.
	answers := stops := waiting := left := writeCount := 0.
	wrong := OrderedCollection new.
	cases := self newCases
]

{ #category : 'testing' }
DsStopCheck >> isRight [
	"Whether nothing went wrong so far."

	^ wrong isEmpty and: [ waiting = 0 and: [ left = 0 ] ]
]

{ #category : 'cases' }
DsStopCheck >> keptSumOf: numbers [
	"Two jobs, the second with what the first one kept."

	| kept |
	kept := ((pool partition: numbers into: 4) collect: [ :each | each * 3 ]) keep.
	kept size = numbers size ifFalse: [ ^ 'a wrong size' ].
	^ [ kept sum ] ensure: [ kept drop ]
]

{ #category : 'workers' }
DsStopCheck >> leftovers [
	"The directories of the jobs, and those of the kept collections that nobody holds any more. The pool and each worker have some."

	| own |
	own := DsKeptStore directoryNameOf: shared kept id.
	^ (directory directories flatCollect: [ :each | each directories ]) select: [ :each |
		  (each basename beginsWith: 'job-') or: [ (each basename beginsWith: 'kept-') and: [ each basename ~= own ] ] ]
]

{ #category : 'cases' }
DsStopCheck >> newCases [
	"What a user asks, each with the answer of a plain loop."

	| numbers text |
	numbers := (1 to: 20000) collect: [ :each | each * 7919 \\ 10007 ].
	text := String new: 300000 streamContents: [ :stream | 1 to: 40000 do: [ :each | stream print: each * each ] ].
	^ {
		  ([ (pool submit: [ :number | number * number ] with: 1234567) value ] -> (1234567 * 1234567)).
		  ([ (pool submit: [ :string | string reversed ] with: text) value ] -> text reversed).
		  ([ self sumsOf: numbers ] -> (self plainSumsOf: numbers)).
		  ([ (pool inBackground: [ self sumsOf: numbers ]) value ] -> (self plainSumsOf: numbers)).
		  ([ (pool partition: numbers into: 5) sorted asArray ] -> numbers sorted asArray).
		  ([ self keptSumOf: numbers ] -> (numbers sum * 3)).
		  ([ ((pool partition: numbers into: 4) collect: [ :each | each * 5 ]) saved sum ] -> (numbers sum * 5)).
		  ([ shared sum + shared size ] -> 50025000).
		  ([ self writtenLinesOf: numbers ] -> (numbers collect: [ :each | each printString ])) }
]

{ #category : 'workers' }
DsStopCheck >> open [
	"A pool whose workers all join as those of other machines do."

	secret := DsHandshake newSecret.
	processes := OrderedCollection new.
	directory := DsPoolDirectory create.
	results := DsPoolDirectory create.
	pool := DsPool new
		        workerCount: 0;
		        storageIn: directory;
		        listenOn: '127.0.0.1' port: 0 secret: secret;
		        start;
		        yourself.
	workerCount timesRepeat: [ self startWorker ].
	pool waitForWorkers: workerCount within: 1 minute.
	shared := ((pool partition: (1 to: 10000) into: 6) collect: [ :each | each + 1 ]) keep
]

{ #category : 'cases' }
DsStopCheck >> plainSumsOf: numbers [

	| sums |
	sums := Dictionary new.
	numbers do: [ :each | sums at: each \\ 97 put: (sums at: each \\ 97 ifAbsent: [ 0 ]) + each ].
	^ sums associations sorted: [ :a :b | a key < b key ]
]

{ #category : 'workers' }
DsStopCheck >> remove: aDirectory [
	"On Windows a file that somebody left open stays."

	[ DsSystem current insist: [ aDirectory ensureDeleteAll ] ]
		on: Error
		do: [ :error | left := left + 1 ]
]

{ #category : 'workers' }
DsStopCheck >> removeDirectory [
	"Each pool and each worker has a directory in mine, and removes it."

	self waitUntil: [ directory directories isEmpty ] before: Time millisecondClockValue + 20000.
	left := left + directory directories size.
	self remove: directory
]

{ #category : 'reporting' }
DsStopCheck >> report [

	^ String streamContents: [ :stream |
			  stream nextPutAll:
				  ('{1} processes were stopped. {2} answers came. {3} things were wrong. {4} processes waited for ever. {5} workers or directories were left.'
					   format: {
							   stops.
							   answers.
							   wrong size.
							   waiting.
							   left }).
			  (wrong first: (wrong size min: 5)) do: [ :each |
					  stream
						  lf;
						  nextPutAll: each ] ]
]

{ #category : 'running' }
DsStopCheck >> round [

	self open.
	[
		self evaluateTogether: ((1 to: userCount) collect: [ :each | [ self use ] ]).
		self evaluateTogether: (cases collect: [ :each | [ self answer: each ] ]).
		self checkLeftovers.
		self stopPool.
		self checkFiles ] ensure: [ self close ]
]

{ #category : 'running' }
DsStopCheck >> run: rounds [

	rounds timesRepeat: [
			self round.
			self stopStart ].
	^ self report
]

{ #category : 'accessing' }
DsStopCheck >> seconds: anInteger [
	"How long the processes of a round go on."

	seconds := anInteger
]

{ #category : 'accessing' }
DsStopCheck >> seed: anInteger [

	random := Random seed: anInteger
]

{ #category : 'workers' }
DsStopCheck >> startWorker [

	| image arguments |
	arguments := {
		             '127.0.0.1'.
		             pool joinPort.
		             secret.
		             directory.
		             0 }.
	image := directory / ('worker-{1}.image' format: { processes size }).
	(DsImageCopy to: image onStart: [ DsWorker perform: #join:port:secret:in:dataPort: withArguments: arguments ]) write.
	processes add: (DsProcess
			 startImage: image
			 memory: 512 * 1024 * 1024
			 arguments: #( 'worker' )
			 log: directory / (image basename , '.log'))
]

{ #category : 'stopping' }
DsStopCheck >> stopIn: aCase [
	"Most of the moments are early, where there is more to break. I stand for the answer that did not come."

	| moment answer |
	moment := (random next squared * 200) ceiling milliSeconds.
	answer := random next < 0.5
		          ifTrue: [ [ self valueOf: aCase ] valueWithin: moment onTimeout: [ self ] ]
		          ifFalse: [ self valueOf: aCase terminatedAfter: moment ].
	answer == self
		ifTrue: [ stops := stops + 1 ]
		ifFalse: [ self check: answer of: aCase ]
]

{ #category : 'stopping' }
DsStopCheck >> stopPool [
	"Whoever stops the pool is stopped too. Then another one stops it."

	| process |
	process := [ pool stop ] fork.
	(random nextIntegerBetween: 1 and: 30) milliSeconds wait.
	self evaluateTogether: {
			[ process terminate ].
			[ pool stop ] }
]

{ #category : 'stopping' }
DsStopCheck >> stopStart [
	"Stop who starts a pool. The pool then runs, or it leaves nothing."

	| process |
	directory := DsPoolDirectory create.
	pool := DsPool new
		        workerCount: 2;
		        storageIn: directory;
		        yourself.
	process := [ pool start ] fork.
	(random nextIntegerBetween: 1 and: 300) milliSeconds wait.
	self evaluateTogether: { [
			process terminate.
			pool isRunning ifTrue: [
					self answer: cases first.
					pool stop ] ] }.
	self removeDirectory
]

{ #category : 'cases' }
DsStopCheck >> sumsOf: numbers [
	"An exchange."

	^ (((pool partition: numbers into: 5) collect: [ :each | each \\ 97 -> each ]) reduceByKey: [ :a :b | a + b ]) asArray sorted: [
		  :a
		  :b | a key < b key ]
]

{ #category : 'stopping' }
DsStopCheck >> use [
	"Ask again and again, and most of the time stop who asks."

	| end |
	end := Time millisecondClockValue + (seconds * 1000).
	[ Time millisecondClockValue < end ] whileTrue: [
			| case |
			case := cases atRandom: random.
			random next < 0.7
				ifTrue: [ self stopIn: case ]
				ifFalse: [ self answer: case ] ]
]

{ #category : 'accessing' }
DsStopCheck >> userCount: anInteger [
	"How many processes use the pool at the same time."

	userCount := anInteger
]

{ #category : 'answers' }
DsStopCheck >> valueOf: aCase [
	"An error is a wrong answer."

	^ [ aCase key value ]
		  on: Error
		  do: [ :error | error class name , ': ' , error messageText asString ]
]

{ #category : 'stopping' }
DsStopCheck >> valueOf: aCase terminatedAfter: aDuration [

	| answer process |
	answer := self.
	process := [ answer := self valueOf: aCase ] fork.
	aDuration wait.
	process terminate.
	^ answer
]

{ #category : 'waiting' }
DsStopCheck >> waitUntil: aBlock before: aMoment [

	[ aBlock value or: [ Time millisecondClockValue > aMoment ] ] whileFalse: [ 20 milliSeconds wait ]
]

{ #category : 'accessing' }
DsStopCheck >> workerCount: anInteger [

	workerCount := anInteger
]

{ #category : 'cases' }
DsStopCheck >> writtenLinesOf: numbers [
	"This process gets the files from the workers itself, through its own connections. Nobody stops it while it reads the files afterwards: Pharo leaves a file open when its reader is stopped, and that is not what I look for."

	| target files |
	writeCount := writeCount + 1.
	target := results / writeCount printString.
	(pool partition: numbers into: self fileCount) writeLinesTo: target.
	files := (target files sorted: [ :a :b | a basename < b basename ]) asArray.
	^ DsUndisturbed value: [ files flatCollect: [ :each | each contents lines ] ]
]
