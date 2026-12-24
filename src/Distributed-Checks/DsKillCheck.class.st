"
I end a worker with signal 9 at a random moment of a job with an exchange, many times, and look at each result, and at the processes and files that are left. Then I do the same to the image that runs the job.

```smalltalk
DsKillCheck new killWorkers: 50.
DsKillCheck new killImages: 5
```

Both answer a text with what they found.
"
Class {
	#name : 'DsKillCheck',
	#superclass : 'Object',
	#instVars : [
		'workerCount',
		'random',
		'wrong',
		'kills',
		'filesLeft'
	],
	#category : 'Distributed-Checks-Failures',
	#package : 'Distributed-Checks',
	#tag : 'Failures'
}

{ #category : 'workers' }
DsKillCheck >> addPidsOf: aPool to: seen [
	"Each number with the last time when a worker had it. The system gives the number of a dead process to a new one, soon on Windows."

	(self pidsOf: aPool) do: [ :each | seen at: each put: DateAndTime now ]
]

{ #category : 'images' }
DsKillCheck >> driveIn: aDirectory [
	"In the image that will be killed: run jobs without end, and write who works for it."

	| pool |
	pool := DsPool workers: workerCount.
	(self resultIn: pool) asArray.
	aDirectory / 'where' writeStreamDo: [ :stream | stream nextPutAll: pool directory fullName ].
	aDirectory / 'pids' writeStreamDo: [ :stream |
			(self pidsOf: pool) do: [ :each |
					stream
						print: each;
						lf ] ].
	(aDirectory / 'ready') ensureCreateFile.
	[ self exchangeIn: pool ] repeat
]

{ #category : 'jobs' }
DsKillCheck >> elements [
	"Enough of them for a job of some tenths of a second."

	^ 1 to: 12000000
]

{ #category : 'jobs' }
DsKillCheck >> exchangeIn: aPool [
	"Each element has a key of its own. So the workers write or read files nearly all the time, and a kill finds some open."

	^ (((aPool partition: (1 to: 4000000) into: workerCount * 2) collect: [ :each | each * 7919 \\ 4000037 -> each ]) reduceByKey: [
		   :a
		   :b | a + b ]) size
]

{ #category : 'jobs' }
DsKillCheck >> expected [

	| sums |
	sums := Dictionary new.
	self elements do: [ :each |
			| key |
			key := each * 7919 \\ 5003.
			sums at: key put: (sums at: key ifAbsent: [ 0 ]) + each ].
	^ sums associations sorted: [ :a :b | a value > b value or: [ a value = b value and: [ a key < b key ] ] ]
]

{ #category : 'initialization' }
DsKillCheck >> initialize [

	super initialize.
	workerCount := 4.
	kills := 0.
	wrong := 0.
	filesLeft := 0.
	random := Random new
]

{ #category : 'images' }
DsKillCheck >> killImages: times [
	"As many times, end an image that runs a job, and wait for the end of its workers."

	| seconds |
	seconds := (1 to: times) collect: [ :each | self secondsToEndAfterKilling ].
	^ '{1} images ended: their workers and files were gone after {2} s' format: {
			  times.
			  (seconds collect: [ :each | each ifNil: [ 'more than 60' ] ifNotNil: [ each roundTo: 0.1 ] ]) }
]

{ #category : 'workers' }
DsKillCheck >> killWorkers: times [
	"As many times, end one worker while a job runs. A round whose job was over first does not count."

	| pool pids expected seconds directory rounds |
	expected := self expected.
	pool := DsPool workers: workerCount.
	directory := pool directory.
	pids := Dictionary new.
	rounds := 0.
	[
		(self resultIn: pool) asArray.
		seconds := [ (self resultIn: pool) asArray ] timeToRun asMilliSeconds / 1000.0.
		[ kills < times and: [ rounds < (times * 3) ] ] whileTrue: [
				rounds := rounds + 1.
				self addPidsOf: pool to: pids.
				self round: pool within: seconds expecting: expected.
				self addPidsOf: pool to: pids ] ] ensure: [ pool stop ].
	^ '{1} workers ended in {2} jobs of about {3} s: {4} wrong results, {5} jobs that left files, {6} of {7} processes left, directory left: {8}'
		  format: {
				  kills.
				  rounds.
				  (seconds roundTo: 0.01).
				  wrong.
				  filesLeft.
				  (self runningOf: pids) size.
				  pids size.
				  directory exists }
]

{ #category : 'workers' }
DsKillCheck >> pidsOf: aPool [

	^ aPool workers collect: [ :each | each process pid ]
]

{ #category : 'jobs' }
DsKillCheck >> resultIn: aPool [
	"Two exchanges: the sums of a key, then a sort."

	^ (((aPool partition: self elements into: 12) collect: [ :each | each * 7919 \\ 5003 -> each ]) reduceByKey: [ :a :b | a + b ])
		  sorted: [ :a :b | a value > b value or: [ a value = b value and: [ a key < b key ] ] ]
]

{ #category : 'workers' }
DsKillCheck >> round: aPool within: seconds expecting: anArray [

	| isOver result |
	isOver := false.
	[
		(seconds * random next * 1000) rounded milliSeconds wait.
		isOver ifFalse: [
				DsSystem current kill: ((self pidsOf: aPool) atRandom: random).
				kills := kills + 1 ] ] forkAt: Processor activePriority + 1.
	result := [ (self resultIn: aPool) asArray ]
		          on: Error
		          do: [ :error | error messageText ].
	isOver := true.
	result = anArray ifFalse: [
			wrong := wrong + 1.
			Transcript
				show: (result printString contractTo: 1000);
				cr ].
	(aPool directory directories anySatisfy: [ :each | each basename beginsWith: 'job-' ]) ifTrue: [ filesLeft := filesLeft + 1 ]
]

{ #category : 'workers' }
DsKillCheck >> runningOf: seen [
	"The numbers of the processes that still run. A process that started later is another one."

	^ seen keys select: [ :each | DsSystem current isRunning: each since: (seen at: each) ]
]

{ #category : 'images' }
DsKillCheck >> secondsToEndAfterKilling [
	"Answer nil when something is left after a minute."

	| directory driver |
	directory := DsPoolDirectory create.
	^ [
		  | image pids where start |
		  image := directory / 'driver.image'.
		  (DsImageCopy to: image onStart: [ self driveIn: directory ]) write.
		  driver := DsProcess
			            startImage: image
			            memory: 512 * 1024 * 1024
			            arguments: #( 'driver' )
			            log: directory / 'driver.log'.
		  self waitAtMost: 60 until: [ (directory / 'ready') exists ].
		  pids := ((directory / 'pids') contents lines collect: [ :each | each asInteger -> DateAndTime now ]) asDictionary.
		  where := (directory / 'where') contents asFileReference.
		  (random nextIntegerBetween: 1 and: 2000) milliSeconds wait.
		  driver kill.
		  start := Time millisecondClockValue.
		  (self waitAtMost: 60 until: [ (self runningOf: pids) isEmpty and: [ where exists not ] ]) ifTrue: [
			  Time millisecondClockValue - start / 1000.0 ] ] ensure: [
			  driver ifNotNil: [ driver kill ].
			  DsSystem current insist: [ directory ensureDeleteAll ] ]
]

{ #category : 'initialization' }
DsKillCheck >> seed: anInteger [

	random := Random seed: anInteger
]

{ #category : 'images' }
DsKillCheck >> waitAtMost: seconds until: aBlock [
	"Answer whether the block answered true in time."

	| end |
	end := Time millisecondClockValue + (seconds * 1000).
	[ aBlock value ] whileFalse: [
			Time millisecondClockValue > end ifTrue: [ ^ false ].
			20 milliSeconds wait ].
	^ true
]
