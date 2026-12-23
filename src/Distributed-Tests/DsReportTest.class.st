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
DsReportTest >> testTablesOfTheInspector [

	| job tables |
	self sums asArray.
	job := pool newestJob.
	tables := {
		          (job inspectionStages: SpPresenter new).
		          (job inspectionTasks: SpPresenter new).
		          (job stages first inspectionTasks: SpPresenter new).
		          (pool inspectionJobs: SpPresenter new).
		          (pool inspectionWorkers: SpPresenter new) }.
	tables do: [ :table |
			self denyEmpty: table items.
			table columns do: [ :column |
					self assert: (column readObject: table items first) isString.
					table items copy sort: column sortFunction ] ].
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
