"
I run a plan, in the process that asks for its result, and wait there. Other processes of the image go on.

I submit the tasks of a stage when the stages before it are complete. When a task fails for a reason of its own, I stop. When a task cannot read what another one wrote, I run that other one again.

	pool := DsPool workers: 2.
	((pool partition: (1 to: 100)) collect: [ :each | each squared ]) asArray.
	pool jobs last
"
Class {
	#name : 'DsJob',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'number',
		'stages',
		'events',
		'futures',
		'isCancelled',
		'startedAt',
		'endedAt',
		'output',
		'node',
		'stagesOfExchanges',
		'plan',
		'state',
		'finalStage',
		'naming'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsJob class >> pool: aPool node: aNode output: anOutput [
	"The elements of the node go to the output."

	^ self new
		  setPool: aPool node: aNode output: anOutput;
		  yourself
]

{ #category : 'planning' }
DsJob >> addStageFor: aNode output: anOutput [
	"The stages before come first, so that a number is larger than those it depends on. When something that was kept has gone, more of them are added later."

	| stage |
	stage := DsStage node: aNode output: anOutput.
	stage exchanges do: [ :each | self stagesFor: each ].
	stages := stages copyWith: stage.
	stage number: stages size.
	^ stage
]

{ #category : 'running' }
DsJob >> advance: aStage [
	"Submit what can run now: the missing tasks of the stage, or those of the stages before it."

	aStage isComplete ifTrue: [ ^ self ].
	aStage isPrepared ifFalse: [
			| before |
			before := aStage exchanges asArray flatCollect: [ :each | self stagesFor: each ].
			before do: [ :each | self advance: each ].
			(before allSatisfy: [ :each | each isComplete ]) ifFalse: [ ^ self ].
			aStage prepareIn: self ].
	aStage missing do: [ :index |
			(self submit: index of: aStage) ifFalse: [
					aStage missed: index.
					^ self advance: aStage ] ]
]

{ #category : 'private' }
DsJob >> bringTo: aSaved with: aFetcher [
	"Answer whether all the partitions are there."

	finalStage results doWithIndex: [ :each :index |
			(aSaved has: index) ifFalse: [
					| stored |
					stored := each value.
					(pool bring: stored to: (aSaved fileFor: index) with: aFetcher)
						ifTrue: [ aSaved add: (stored in: pool storage path: (aSaved fileFor: index) fullName) at: index ]
						ifFalse: [
								finalStage forget: stored storage path: stored path.
								finalStage hasLostTooMuch ifTrue: [ DsError signal: 'The pool cannot read what the workers write: ' , stored storage ] ] ] ].
	^ aSaved isComplete
]

{ #category : 'operations' }
DsJob >> cancel [
	"Stop the job from another process. The one that waits for it gets a DsCancelled."

	DsUndisturbed value: [
			isCancelled := true.
			events nextPut: nil ]
]

{ #category : 'running' }
DsJob >> close [
	"Leave nothing behind: no task that still runs, no program in the workers, no file, no data here. I have no number when I was stopped before I began."

	| removal |
	state = 'done' ifFalse: [
			state := isCancelled
				         ifTrue: [ 'cancelled' ]
				         ifFalse: [ 'failed' ] ].
	endedAt := DateAndTime now.
	futures do: [ :each | each isDone ifFalse: [ each cancel ] ].
	futures := IdentitySet new.
	self programs do: [ :each | pool forgetProgram: each ].
	number ifNotNil: [ pool removeFilesOf: self ].
	removal := self removalOfUnfinishedFiles.
	plan := self plan.
	stages do: [ :each | each close ].
	node := output := finalStage := stagesOfExchanges := nil.
	removal value
]

{ #category : 'private' }
DsJob >> complete: aStage [

	[
		self advance: aStage.
		aStage isComplete ] whileFalse: [ self handle: self nextEvent ]
]

{ #category : 'accessing' }
DsJob >> directoryName [
	"The directory of my files in each storage."

	^ 'job-' , number printString
]

{ #category : 'private' }
DsJob >> endWell: aValue [

	state := 'done'.
	^ aValue
]

{ #category : 'accessing' }
DsJob >> endedAt [

	^ endedAt
]

{ #category : 'operations' }
DsJob >> execute: aBlock [
	"The block asks for results. Afterwards I am over, also when the process that waits for me was stopped."

	^ DsUndisturbed
		  evaluate: [
				  pool addJob: self.
				  startedAt := DateAndTime now.
				  state := 'running'.
				  DsUserInterface showing: self while: [ self endWell: aBlock value ] ]
		  thenAlways: [ self close ]
]

{ #category : 'running' }
DsJob >> handle: anEvent [
	"A task has ended."

	| stage index future details |
	isCancelled ifTrue: [ DsCancelled signal: 'The job was cancelled' ].
	stage := anEvent first.
	index := anEvent second.
	future := anEvent third.
	DsUndisturbed value: [ futures remove: future ].
	future hasFailed ifFalse: [ ^ stage resultAt: index put: future value ].
	stage taskEnded: index.
	details := future error distributedDetails.
	details isArray ifFalse: [ ^ future value ].
	details first = #missingData ifTrue: [
			^ self
				  lost: details second
				  path: details third
				  for: stage
				  at: index
				  because: future ].
	details first = #missingKept ifTrue: [
			pool forgetKept: details second index: details third in: details fourth.
			^ stage missed: index ].
	future value
]

{ #category : 'inspector' }
DsJob >> inspectionReport: aBuilder [

	<inspectorPresentationOrder: 2 title: 'Report'>
	^ aBuilder newText
		  text: self report;
		  beNotEditable;
		  yourself
]

{ #category : 'inspector' }
DsJob >> inspectionStages: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Stages'>
	^ DsUserInterface
		  tableOf: [ stages asArray ]
		  columns: {
				  {
					  'Stage'.
					  [ :stage | stage number ] }.
				  {
					  'State'.
					  [ :stage | stage state ] }.
				  {
					  'Tasks'.
					  [ :stage |
						  '{1}/{2}' format: {
								  stage doneCount.
								  stage taskCount } ] }.
				  (DsJobReport seconds: [ :stage | stage seconds ] titled: 'Time').
				  {
					  'Rows in'.
					  [ :stage | stage counters rowsRead ] }.
				  {
					  'Rows out'.
					  [ :stage | stage counters rowsWritten ] }.
				  (DsJobReport bytes: [ :stage | stage counters bytesRead ] titled: 'Read').
				  (DsJobReport bytes: [ :stage | stage counters bytesWritten ] titled: 'Written').
				  (DsJobReport bytes: [ :stage | stage counters bytesSpilled ] titled: 'Spilled').
				  {
					  'Skew'.
					  [ :stage | stage skew ratio ].
					  [ :ratio | DsSkew textOfRatio: ratio ] }.
				  {
					  'From kept'.
					  [ :stage | stage keptCount ] }.
				  (DsJobReport seconds: [ :stage | stage slowestTask ifNotNil: [ :task | task seconds ] ] titled: 'Slowest task').
				  {
					  'From'.
					  [ :stage | stage label ] } }
		  for: self
		  builder: aBuilder
]

{ #category : 'inspector' }
DsJob >> inspectionTasks: aBuilder [

	<inspectorPresentationOrder: 1 title: 'Tasks'>
	^ DsStage tableOf: [ stages flatCollect: [ :each | each tasks ] as: Array ] for: self builder: aBuilder
]

{ #category : 'testing' }
DsJob >> isRunning [

	^ startedAt isNotNil and: [ endedAt isNil ]
]

{ #category : 'running' }
DsJob >> lost: aStorage path: aPath for: aStage at: index because: aFuture [
	"The stage reads files that were lost. Make them again, and give its tasks the new ones. A file that kept a partition is not made again: the partition is computed."

	(pool forgetKeptIn: aStorage path: aPath) ifTrue: [ ^ aStage missed: index ].
	aStage forgetPieces.
	aStage exchanges do: [ :exchange |
			(self stagesFor: exchange) do: [ :each |
					each forget: aStorage path: aPath.
					each hasLostTooMuch ifTrue: [ aFuture value ] ] ]
]

{ #category : 'private' }
DsJob >> nextEvent [
	"Wait for the end of a task. The windows must not wait with me."

	DsUserInterface isWaiting ifTrue: [ DsUserInterface liveUntil: [ events isEmpty not ] ].
	^ events next
]

{ #category : 'accessing' }
DsJob >> number [

	^ number
]

{ #category : 'accessing' }
DsJob >> number: anInteger [

	number := anInteger
]

{ #category : 'running' }
DsJob >> pieceCount [
	"Answer how many tasks the last stage has. The stages before it run now."

	finalStage want: #(  ).
	[
		self advance: finalStage.
		finalStage isPrepared ] whileFalse: [ self handle: self nextEvent ].
	^ finalStage pieces size
]

{ #category : 'printing' }
DsJob >> plan [
	"Answer the text of #plan of a DsCollection."

	^ plan ifNil: [
		  String streamContents: [ :stream | stages do: [ :each | each printPlanOn: stream in: self ] separatedBy: [ stream cr ] ] ]
]

{ #category : 'accessing' }
DsJob >> pool [

	^ pool
]

{ #category : 'printing' }
DsJob >> printOn: aStream [

	super printOn: aStream.
	aStream nextPut: $(.
	number ifNotNil: [
			aStream
				print: number;
				nextPutAll: ', ' ].
	aStream
		nextPutAll: self state;
		nextPutAll: ', ';
		print: stages size;
		nextPutAll: (stages size = 1
				 ifTrue: [ ' stage)' ]
				 ifFalse: [ ' stages)' ])
]

{ #category : 'accessing' }
DsJob >> programs [
	"Those of all my stages, until I am closed."

	^ stages flatCollect: [ :each | each programs ]
]

{ #category : 'accessing' }
DsJob >> progress [
	"From 0 to 1: how much of the tasks is done. A stage counts as much as another."

	^ (stages inject: 0 into: [ :sum :each | sum + each progress ]) / stages size
]

{ #category : 'private' }
DsJob >> removalOfUnfinishedFiles [
	"Answer a block for the end, when I have let go of my stages. A task that was cancelled may still make a file, and the process that names the files goes on when the one that waits for it is stopped: the block waits for both."

	| programs files |
	output hasFilesOfItsOwn ifFalse: [ ^ [ ] ].
	programs := finalStage programs.
	files := output.
	^ [
		  pool waitForTasksOf: programs.
		  naming critical: [ files removeUnfinished ] ]
]

{ #category : 'printing' }
DsJob >> report [
	"Answer a text with the time and the sizes of each stage, and its slowest task."

	^ (DsJobReport on: self) text
]

{ #category : 'running' }
DsJob >> run [
	"Answer the value of each task of the last stage, in the order of the partitions."

	^ self execute: [
			  self complete: finalStage.
			  finalStage values ]
]

{ #category : 'running' }
DsJob >> saveIn: aSaved [
	"Bring the files that the tasks of the last stage wrote to the pool. A worker may be lost before its file is here: then its task runs again."

	self execute: [
			| fetcher |
			fetcher := pool newDataFetcher.
			DsUndisturbed
				evaluate: [
						[
							self complete: finalStage.
							aSaved partitionCount: finalStage results size.
							self bringTo: aSaved with: fetcher ] whileFalse ]
				thenAlways: [ fetcher close ] ]
]

{ #category : 'accessing' }
DsJob >> seconds [
	"How long I ran, up to now when I still do, or nil."

	^ startedAt ifNotNil: [ ((endedAt ifNil: [ DateAndTime now ]) - startedAt) asMilliSeconds / 1000.0 ]
]

{ #category : 'initialization' }
DsJob >> setPool: aPool node: aNode output: anOutput [

	pool := aPool.
	node := aNode.
	output := anOutput.
	isCancelled := false.
	events := DsQueue new.
	naming := DsLock new.
	futures := IdentitySet new.
	stages := #(  ).
	stagesOfExchanges := IdentityDictionary new.
	finalStage := self addStageFor: node output: output
]

{ #category : 'accessing' }
DsJob >> stages [

	^ stages
]

{ #category : 'planning' }
DsJob >> stagesFor: anExchange [
	"Answer the stages that write what the exchange moves, one for each of its inputs. An exchange that is read twice is done once."

	^ stagesOfExchanges
		  at: anExchange
		  ifAbsent: [
		  stagesOfExchanges
			  at: anExchange
			  put: (anExchange inputs collect: [ :each | self addStageFor: each output: anExchange output ]) ]
]

{ #category : 'accessing' }
DsJob >> startedAt [

	^ startedAt
]

{ #category : 'accessing' }
DsJob >> state [
	"'waiting', 'running', 'done', 'failed' or 'cancelled'."

	^ state ifNil: [ 'waiting' ]
]

{ #category : 'running' }
DsJob >> submit: index of: aStage [
	"Answer whether the task has something to begin from."

	| piece placement task future |
	placement := DsPlacement new.
	piece := ((aStage pieces at: index) forTask: placement) ifNil: [ ^ false ].
	aStage program ifNil: [ aStage program: (pool programFor: (DsStageProgram branches: aStage branches output: aStage output)) ].
	task := DsTask work: (DsStageTask
			         program: aStage program
			         piece: piece
			         stage: aStage number
			         partition: index
			         directory: self directoryName).
	task program: aStage program.
	task placement: placement.
	task timeLimit: pool taskTimeLimit.
	task lateness: [ :seconds | aStage isLate: seconds ].
	future := DsUndisturbed value: [ futures add: task future ].
	pool submitTask: task.
	aStage task: task startedAt: index piece: piece.
	future whenDone: [ :ended |
			events nextPut: {
					aStage.
					index.
					ended } ].
	^ true
]

{ #category : 'running' }
DsJob >> valuesFrom: start to: stop [
	"Answer the values of these tasks of the last stage. For who does not need all of them."

	| last |
	last := finalStage.
	last want: (start to: stop).
	self complete: last.
	^ (start to: stop) collect: [ :index | (last results at: index) value ]
]

{ #category : 'running' }
DsJob >> writeFiles [
	"Have the tasks of the last stage write their files. These get their names when all of them are complete: all, or none when I am stopped before."

	self execute: [
			| names |
			self complete: finalStage.
			names := finalStage values.
			naming critical: [ output nameFiles: names ] ]
]
