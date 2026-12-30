"
I test what one sees of a job: its state, its report, its tables in the inspector, and the windows that go on while it runs.
"
Class {
	#name : 'DsReportTest',
	#superclass : 'TestCase',
	#instVars : [
		'pool'
	],
	#category : 'Distributed-Tests-Collections',
	#package : 'Distributed-Tests',
	#tag : 'Collections'
}

{ #category : 'accessing' }
DsReportTest class >> resources [

	^ { DsPoolResource }
]

{ #category : 'asserting' }
DsReportTest >> assertTableHasRows: aTable [
	"Each column has a text for a row, and can sort the rows."

	self denyEmpty: aTable items.
	aTable columns do: [ :column |
			self assert: (column readObject: aTable items first) isString.
			aTable items copy sort: column sortFunction ]
]

{ #category : 'running' }
DsReportTest >> setUp [

	super setUp.
	pool := DsPoolResource current pool
]

{ #category : 'tests' }
DsReportTest >> sums [
	"A collection with an exchange."

	^ ((pool partition: (1 to: 1000)) collect: [ :each | each \\ 10 -> each ]) reduceByKey: [ :a :b | a + b ]
]

{ #category : 'tests' }
DsReportTest >> testBackgroundEndsAfterItsJob [
	"Also when the job fails: who waits for the value then finds nothing that still runs."

	| future |
	future := pool inBackground: [ ((pool partition: #( 0 )) collect: [ :each | 1 / each ]) asArray ].
	self assert: future error class equals: DsRemoteError.
	self deny: pool newestJob isRunning
]

{ #category : 'tests' }
DsReportTest >> testBackgroundIsCancelled [

	| future |
	future := pool inBackground: [ ((pool partition: (1 to: 10)) collect: [ :each | 1 minute wait ]) asArray ].
	[ pool newestJob isNotNil and: [ pool newestJob isRunning ] ] whileFalse: [ 10 milliSeconds wait ].
	future cancel.
	self should: [ future value ] raise: DsCancelled.
	self deny: pool newestJob isRunning.
	self assert: self sums size equals: 10
]

{ #category : 'tests' }
DsReportTest >> testBackgroundSignalsItsError [

	self
		should: [ (pool inBackground: [ ((pool partition: #( 0 )) collect: [ :each | 1 / each ]) asArray ]) value ]
		raise: DsRemoteError
]

{ #category : 'tests' }
DsReportTest >> testBackgroundValue [

	self assert: (pool inBackground: [ self sums size ]) value equals: 10
]

{ #category : 'tests' }
DsReportTest >> testDataIsForgotten [
	"The pool remembers its last jobs. They must not hold what they moved."

	| elements weak |
	elements := (1 to: 1000) collect: [ :each | each printString ].
	weak := WeakArray with: elements.
	self assert: ((pool partition: elements) collect: [ :each | each size ]) sum equals: 2893.
	elements := nil.
	3 timesRepeat: [ Smalltalk garbageCollect ].
	self assert: weak first isNil
]

{ #category : 'tests' }
DsReportTest >> testFailedJob [

	self should: [ ((pool partition: (1 to: 10)) collect: [ :each | each / 0 ]) asArray ] raise: DsRemoteError.
	self assert: pool newestJob state equals: 'failed'.
	self assert: pool newestJob stages first state equals: 'stopped'.
	self assert: (pool newestJob stages first tasks anySatisfy: [ :each | each state = 'failed' ]).
	self assert: (pool newestJob report includesSubstring: 'failed')
]

{ #category : 'tests' }
DsReportTest >> testReport [

	| job stage lines |
	self sums asArray.
	job := pool newestJob.
	self assert: job state equals: 'done'.
	self assert: job progress equals: 1.
	self assert: job stages size equals: 2.
	stage := job stages first.
	self assert: stage doneCount equals: stage taskCount.
	self assert: stage counters rowsRead equals: 1000.
	self assert: stage counters bytesWritten > 0.
	self assert: stage slowestTask seconds equals: (stage tasks collect: [ :each | each seconds ]) max.
	self assert: stage slowestTask workerNames size equals: 1.
	lines := job report lines.
	self assert: (lines first beginsWith: 'Job ').
	self assert: (lines third includesSubstring: 'slowest task').
	self assert: (lines fourth includesSubstring: '1000').
	self assert: (job report includesSubstring: 'Stage 2')
]

{ #category : 'tests' }
DsReportTest >> testReportOfAKeptCollection [

	| kept report |
	kept := (pool partition: (1 to: 100) into: 4) keep.
	self assert: (kept kept report includesSubstring: 'Kept: Interval of 100 elements').
	self assert: (kept kept report includesSubstring: '0 partitions').
	2 timesRepeat: [ self assert: kept sum equals: 5050 ].
	self assert: pool newestJob stages first keptCount equals: 4.
	report := kept kept report.
	self assert: (report includesSubstring: '4 of 4 partitions, 100 records').
	self assert: (report includesSubstring: 'Used by 4 tasks').
	self assert: (report lines count: [ :each | each includesSubstring: 'worker-' ]) equals: 4.
	self assert: (pool keptReport includesSubstring: 'Kept: Interval of 100 elements').
	self assert: (pool workers inject: 0 into: [ :sum :each | sum + (pool keptBytesOf: each) ]) equals: kept kept memoryBytes.
	self assertTableHasRows: (kept kept inspectionPartitions: SpPresenter new).
	self assertTableHasRows: (pool inspectionKept: SpPresenter new).
	self assert: (kept kept inspectionReport: SpPresenter new) text equals: report.
	kept drop
]

{ #category : 'tests' }
DsReportTest >> testRunningJob [

	| job future |
	future := pool inBackground: [ ((pool partition: (1 to: 6)) collect: [ :each | (each * 100) milliSeconds wait ]) asArray ].
	[ pool newestJob isNotNil and: [ pool newestJob isRunning and: [ pool newestJob progress > 0 ] ] ] whileFalse: [
		10 milliSeconds wait ].
	job := pool newestJob.
	self assert: job state equals: 'running'.
	self assert: job progress < 1.
	self assert: (job report includesSubstring: '% done').
	future value.
	self assert: job progress equals: 1
]

{ #category : 'tests' }
DsReportTest >> testSkewedPartition [

	| kept |
	kept := ((pool partition: (1 to: 5000)) collect: [ :each |
			         (each \\ 10 = 0
				          ifTrue: [ each ]
				          ifFalse: [ 1 ]) -> each ]) partitionedByKey: 5.
	kept := kept keep.
	self assert: kept size equals: 5000.
	self assert: pool newestJob stages last isSkewed.
	self assert: (pool newestJob report includesSubstring: 'Stage 2 is skewed: task 2-').
	self deny: pool newestJob stages first isSkewed.
	self assert: kept kept skew isLarge.
	self assert: (kept kept report includesSubstring: 'Skewed: the largest partition').
	kept drop
]

{ #category : 'tests' }
DsReportTest >> testTablesOfTheInspector [

	| job |
	self sums asArray.
	job := pool newestJob.
	{
		(job inspectionStages: SpPresenter new).
		(job inspectionTasks: SpPresenter new).
		(job stages first inspectionTasks: SpPresenter new).
		(pool inspectionJobs: SpPresenter new).
		(pool inspectionWorkers: SpPresenter new) } do: [ :table | self assertTableHasRows: table ].
	self assert: (job inspectionReport: SpPresenter new) text equals: job report.
	self assert: (self sums inspectionPlan: SpPresenter new) text equals: self sums plan
]

{ #category : 'tests' }
DsReportTest >> testWindowsLiveDuringAJob [

	| cycles isTicking |
	cycles := 0.
	isTicking := true.
	DsWindowsStub during: [
			| tick |
			tick := nil.
			tick := [
				        cycles := cycles + 1.
				        isTicking ifTrue: [ UIManager default defer: tick ] ].
			UIManager default defer: tick.
			[
				self assert: DsUserInterface isWaiting.
				self
					assert: ((pool partition: (1 to: 4)) collect: [ :each |
								 100 milliSeconds wait.
								 each ]) sum
					equals: 10.
				self
					assert: (pool submit: [
								 100 milliSeconds wait.
								 7 ]) value
					equals: 7 ] ensure: [ isTicking := false ] ].
	self assert: cycles > 5.
	self deny: DsUserInterface isWaiting
]
