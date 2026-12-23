"
I sort and group more data than the memory that all the workers may use, and look at the results and at the memory of each worker, as the operating system counts it.

```smalltalk
DsMemoryCheck new report
```

It takes some minutes and needs some gigabytes of disk. `DsMemoryCheck new count: 1000000; report` is a quick look with less data.

An element is a number with a text of 100 characters. What both must be is computed here with a plain loop that keeps only sums, since this image could not hold the data either.
"
Class {
	#name : 'DsMemoryCheck',
	#superclass : 'Object',
	#instVars : [
		'workerCount',
		'limit',
		'count',
		'peaks',
		'wrong'
	],
	#category : 'Distributed-Checks-Failures',
	#package : 'Distributed-Checks',
	#tag : 'Failures'
}

{ #category : 'private' }
DsMemoryCheck >> addedUp: rows [

	^ {
		  (rows inject: 0 into: [ :sum :each | sum + each first ]).
		  (rows inject: 0 into: [ :sum :each | sum + each second ]).
		  (rows inject: 0 into: [ :sum :each | sum + each third ]).
		  (rows allSatisfy: [ :each | each fourth ]) }
]

{ #category : 'private' }
DsMemoryCheck >> check: aString is: anObject expected: anotherObject [

	anObject = anotherObject ifFalse: [
			wrong add: (String streamContents: [ :stream |
						 stream
							 nextPutAll: aString;
							 nextPutAll: ': ';
							 print: anObject;
							 nextPutAll: ' instead of ';
							 print: anotherObject ]) ]
]

{ #category : 'accessing' }
DsMemoryCheck >> count: anInteger [

	count := anInteger
]

{ #category : 'jobs' }
DsMemoryCheck >> elementsIn: aPool [
	"The keys are the numbers from 1 to the count, each once, in an order that looks random: 7919 and the modulus have no common divisor."

	| modulus |
	modulus := count + 1.
	[ (modulus gcd: 7919) = 1 ] whileFalse: [ self error: 'Take another count' ].
	^ (aPool partition: (1 to: count) into: workerCount * 4) collect: [ :each |
			  | key |
			  key := each * 7919 \\ modulus.
			  key -> (key printPaddedWith: $0 to: 100) ]
]

{ #category : 'jobs' }
DsMemoryCheck >> groupIn: aPool [
	"Five elements for each key, whose texts all stay until the group is complete."

	| groups groupCount |
	groupCount := count // 5.
	groups := (((self elementsIn: aPool) collect: [ :each | each key \\ groupCount -> each value ]) groupByKey collect: [ :each |
			           {
				           each key.
				           each value size.
				           (each value inject: 0 into: [ :sum :text | sum + text asInteger ]) } ]) collectPartitions: [ :all |
			          { {
				          all size.
				          (all inject: 0 into: [ :sum :each | sum + each second ]).
				          (all inject: 0 into: [ :sum :each | sum + each third ]).
				          (all allSatisfy: [ :each | each second between: 4 and: 6 ]) } } ].
	self check: 'The groups' is: (self addedUp: groups asArray) expected: {
			groupCount.
			count.
			(count * (count + 1) // 2).
			true }
]

{ #category : 'initialization' }
DsMemoryCheck >> initialize [

	super initialize.
	workerCount := 2.
	limit := 256 * 1024 * 1024.
	count := 16000000.
	peaks := Dictionary new.
	wrong := OrderedCollection new
]

{ #category : 'accessing' }
DsMemoryCheck >> limit: bytes [

	limit := bytes
]

{ #category : 'reporting' }
DsMemoryCheck >> report [

	| pool |
	pool := DsPool new
		        workerCount: workerCount;
		        memoryLimit: limit;
		        start;
		        yourself.
	^ [
		  String streamContents: [ :stream |
				  self
					  write: 'Sort'
					  of: pool
					  job: [ self sortIn: pool ]
					  on: stream.
				  self
					  write: 'Group by key'
					  of: pool
					  job: [ self groupIn: pool ]
					  on: stream.
				  self writeMemoryOf: pool on: stream ] ] ensure: [ pool stop ]
]

{ #category : 'jobs' }
DsMemoryCheck >> sortIn: aPool [
	"Each partition answers its first and its last key, and whether each key is the one before plus 1: then nothing is missing, double or out of place."

	| rows |
	rows := (((self elementsIn: aPool) sorted: [ :a :b | a key < b key ]) collect: [ :each | each key ]) collectPartitions: [ :keys |
			        | follows |
			        follows := true.
			        keys overlappingPairsDo: [ :a :b | a + 1 = b ifFalse: [ follows := false ] ].
			        { {
				        keys first.
				        keys last.
				        follows } } ].
	rows := rows asArray.
	self check: 'The first key' is: rows first first expected: 1.
	self check: 'The last key' is: rows last second expected: count.
	self check: 'The order inside the partitions' is: (rows allSatisfy: [ :each | each third ]) expected: true.
	self
		check: 'The order of the partitions'
		is: (rows overlappingPairsCollect: [ :a :b | a second + 1 = b first ]) asSet
		expected: (Set with: true)
]

{ #category : 'memory' }
DsMemoryCheck >> watch: aPool while: aBlock [
	"Ask the system twice a second what each worker takes."

	| watcher |
	watcher := [
		           [
			           aPool workers do: [ :each |
					           each process ifNotNil: [ :process |
						           process residentMemory ifNotNil: [ :bytes |
							           peaks at: each name put: (bytes max: (peaks at: each name ifAbsent: [ 0 ])) ] ] ].
			           500 milliSeconds wait ] repeat ] forkAt: Processor userInterruptPriority named: 'Watch the memory of the workers'.
	aBlock ensure: [ watcher terminate ]
]

{ #category : 'reporting' }
DsMemoryCheck >> write: aString of: aPool job: aBlock on: aStream [

	| milliseconds stages |
	milliseconds := [ self watch: aPool while: aBlock ] timeToRun asMilliSeconds.
	stages := aPool jobs last stages.
	aStream
		nextPutAll: aString;
		nextPutAll: ': ';
		print: stages first counters bytesWritten // (1024 * 1024);
		nextPutAll: ' MB exchanged, ';
		nextPutAll: (stages first counters bytesWritten / (limit * workerCount) printShowingDecimalPlaces: 1);
		nextPutAll: ' times the memory of all workers, in ';
		print: milliseconds // 1000;
		nextPutAll: ' s, ';
		print: (stages inject: 0 into: [ :sum :each | sum + each counters bytesSpilled ]) // (1024 * 1024);
		nextPutAll: ' MB written because the memory was short';
		lf
]

{ #category : 'reporting' }
DsMemoryCheck >> writeMemoryOf: aPool on: aStream [

	peaks associations sorted do: [ :each |
			aStream
				nextPutAll: each key;
				nextPutAll: ' took at most ';
				print: each value // (1024 * 1024);
				nextPutAll: ' MB of ';
				print: limit // (1024 * 1024);
				lf ].
	aStream
		print: aPool lostWorkers size;
		nextPutAll: ' workers lost';
		lf.
	wrong ifEmpty: [ aStream nextPutAll: 'The results are right' ] ifNotEmpty: [
			wrong do: [ :each |
					aStream
						nextPutAll: each;
						lf ] ]
]
