"
I test a job whose workers die, hang, are slow, or lose what they wrote.
"
Class {
	#name : 'DsFailureTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool',
		'marks'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'private' }
DsFailureTest >> assertSums: aCollection [

	| expected |
	expected := (0 to: 9) collect: [ :key | key -> ((1 to: 1000) select: [ :each | each \\ 10 = key ]) sum ].
	self assertCollection: aCollection asArray hasSameElements: expected
]

{ #category : 'accessing' }
DsFailureTest >> defaultTimeLimit [

	^ 60 seconds
]

{ #category : 'private' }
DsFailureTest >> firstIn: aDirectory do: aBlock [
	"Answer a block for the workers: the first that evaluates it runs this one. Two of them may do it at the same moment, and only one can make the directory."

	^ [
		  | mark isFirst |
		  mark := aDirectory / 'first'.
		  isFirst := [
			             mark fileSystem createDirectory: mark.
			             true ]
			             on: DirectoryExists
			             do: [ false ].
		  isFirst ifTrue: [ aBlock value ] ]
]

{ #category : 'private' }
DsFailureTest >> jobDirectoriesIn: aDirectory [

	^ aDirectory directories select: [ :each | each basename beginsWith: 'job-' ]
]

{ #category : 'running' }
DsFailureTest >> setUp [

	super setUp.
	pool := DsPool new
		        workerCount: 2;
		        memoryLimit: 512 * 1024 * 1024;
		        start;
		        yourself.
	marks := pool directory / 'marks'.
	marks ensureCreateDirectory
]

{ #category : 'private' }
DsFailureTest >> sums: aBlock [
	"The sums by key of the numbers up to 1000, with an exchange. The block gets each number, before the exchange."

	^ ((pool partition: (1 to: 1000) into: 6) collect: [ :each |
			   aBlock value: each.
			   each \\ 10 -> each ]) reduceByKey: [ :a :b | a + b ]
]

{ #category : 'running' }
DsFailureTest >> tearDown [

	pool ifNotNil: [ pool stop ].
	super tearDown
]

{ #category : 'tests' }
DsFailureTest >> testKilledWorkerAfterTheExchange [

	| kill |
	kill := self firstIn: marks do: [ DsSystem current kill: DsSystem current processId ].
	self assertSums: ((self sums: [ :each |  ]) collect: [ :each |
				 kill value.
				 each ]).
	self assert: pool lostWorkers size equals: 1
]

{ #category : 'tests' }
DsFailureTest >> testKilledWorkerBeforeTheExchange [

	| kill |
	kill := self firstIn: marks do: [ DsSystem current kill: DsSystem current processId ].
	self assertSums: (self sums: [ :each | each = 500 ifTrue: [ kill value ] ]).
	self assert: pool lostWorkers size equals: 1
]

{ #category : 'tests' }
DsFailureTest >> testLateTaskRunsElsewhere [
	"The first worker that gets there waits longer than the test may."

	| wait |
	wait := self firstIn: marks do: [ 1 hour wait ].
	self assertSums: (self sums: [ :each | each = 500 ifTrue: [ wait value ] ]).
	self assert: pool secondAttempts equals: 1.
	self assertEmpty: pool lostWorkers
]

{ #category : 'tests' }
DsFailureTest >> testLostFileIsMadeAgain [
	"The first task after the exchange removes what the tasks before it wrote, except the one file that the other worker may read: Windows does not remove that one. The other worker waits, so that tasks are left that need the files."

	| directory isRemoved remove |
	directory := pool directory.
	isRemoved := marks / 'removed'.
	remove := self firstIn: marks do: [
			          (directory / 'job-1') files do: [ :each |
					          [ each ensureDelete ]
						          on: FileException
						          do: [ :error | "The other files are enough" ] ].
			          isRemoved ensureCreateDirectory ].
	self assertSums: ((self sums: [ :each |  ]) collectPartitions: [ :all |
				 remove value.
				 [ isRemoved exists ] whileFalse: [ 10 milliSeconds wait ].
				 all ]).
	self assert: pool jobs last stages first losses > 0
]

{ #category : 'tests' }
DsFailureTest >> testTaskThatEndsEachWorkerStopsTheJob [

	| error |
	error := [ (self sums: [ :each | each = 500 ifTrue: [ DsSystem current kill: DsSystem current processId ] ]) asArray ]
		         on: DsError
		         do: [ :each | each ].
	self assert: error class equals: DsWorkersLost.
	self assert: (error messageText includesSubstring: 'The task 1-3 lost each of the 3 workers').
	self assertEmpty: (self jobDirectoriesIn: pool directory).
	self assertSums: (self sums: [ :each |  ])
]
