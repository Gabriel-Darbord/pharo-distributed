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
		'bounds',
		'startedAt',
		'endedAt',
		'output',
		'node',
		'stagesOfExchanges',
		'label'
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

{ #category : 'private' }
DsJob >> addStageFor: aNode output: anOutput [
	"The stages before come first, so that a number is larger than those it depends on. An exchange that is read twice is done once."

	| stage |
	stage := DsStage node: aNode output: anOutput.
	stage exchanges do: [ :exchange |
			stagesOfExchanges
				at: exchange
				ifAbsent: [
				stagesOfExchanges at: exchange put: (exchange inputs collect: [ :each | self addStageFor: each output: exchange output ]) ] ].
	stages add: stage.
	stage number: stages size.
	^ stage
]

{ #category : 'private' }
DsJob >> advance: aStage [
	"Submit what can run now: the missing tasks of the stage, or those of the stages before it."

	aStage isComplete ifTrue: [ ^ self ].
	aStage isPrepared ifFalse: [
			| before |
			before := aStage exchanges asArray flatCollect: [ :each | self stagesFor: each ].
			before do: [ :each | self advance: each ].
			(before allSatisfy: [ :each | each isComplete ]) ifFalse: [ ^ self ].
			aStage prepareIn: self ].
	aStage missing do: [ :index | self submit: index of: aStage ]
]

{ #category : 'accessing' }
DsJob >> boundsOf: anExchange ifAbsentPut: aBlock [

	^ bounds at: anExchange ifAbsentPut: aBlock
]

{ #category : 'operations' }
DsJob >> cancel [
	"Stop the job from another process. The one that waits for it gets a DsCancelled."

	isCancelled := true.
	events nextPut: nil
]

{ #category : 'private' }
DsJob >> close [
	"Leave nothing behind: no task that still runs, no program in the workers, no file."

	endedAt := DateAndTime now.
	futures do: [ :each | each isDone ifFalse: [ each cancel ] ].
	futures := IdentitySet new.
	stages do: [ :each | each program ifNotNil: [ :program | pool forgetProgram: program ] ].
	pool removeFilesOf: self
]

{ #category : 'private' }
DsJob >> complete: aStage [

	[
		self advance: aStage.
		aStage isComplete ] whileFalse: [ self handle: events next ]
]

{ #category : 'accessing' }
DsJob >> directoryName [
	"The directory of my files in each storage."

	^ 'job-' , number printString
]

{ #category : 'accessing' }
DsJob >> endedAt [

	^ endedAt
]

{ #category : 'operations' }
DsJob >> execute: aBlock [
	"The block asks for results. Afterwards I am over."

	number := pool addJob: self.
	startedAt := DateAndTime now.
	^ aBlock ensure: [ self close ]
]

{ #category : 'private' }
DsJob >> handle: anEvent [
	"A task has ended."

	| stage index future |
	isCancelled ifTrue: [ DsCancelled signal: 'The job was cancelled' ].
	stage := anEvent first.
	index := anEvent second.
	future := anEvent third.
	futures remove: future.
	future hasFailed ifFalse: [ ^ stage resultAt: index put: future value ].
	stage taskEnded: index.
	(self missingDataOf: future error) ifNil: [ ^ future value ] ifNotNil: [ :details |
			self
				lost: details second
				path: details third
				for: stage
				because: future ]
]

{ #category : 'testing' }
DsJob >> isRunning [

	^ startedAt isNotNil and: [ endedAt isNil ]
]

{ #category : 'private' }
DsJob >> lost: aStorage path: aPath for: aStage because: aFuture [
	"The stage reads files that were lost. Make them again, and give its tasks the new ones."

	aStage forgetPieces.
	aStage exchanges do: [ :exchange |
			(self stagesFor: exchange) do: [ :each |
					each forget: aStorage path: aPath.
					each hasLostTooMuch ifTrue: [ aFuture value ] ] ]
]

{ #category : 'private' }
DsJob >> missingDataOf: anError [
	"Answer what a DsMissingData told of itself, or nil for any other error."

	^ anError distributedDetails ifNotNil: [ :details | (details isArray and: [ details first = #missingData ]) ifTrue: [ details ] ]
]

{ #category : 'accessing' }
DsJob >> number [

	^ number
]

{ #category : 'operations' }
DsJob >> pieceCount [
	"Answer how many tasks the last stage has. The stages before it run now."

	| last |
	last := stages last.
	last want: #(  ).
	[
		self advance: last.
		last isPrepared ] whileFalse: [ self handle: events next ].
	^ last pieces size
]

{ #category : 'printing' }
DsJob >> plan [
	"Answer the text of #plan of a DsCollection."

	^ String streamContents: [ :stream | stages do: [ :each | each printPlanOn: stream in: self ] separatedBy: [ stream cr ] ]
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
		print: stages size;
		nextPutAll: ' stages)'
]

{ #category : 'operations' }
DsJob >> run [
	"Answer the value of each task of the last stage, in the order of the partitions."

	^ self execute: [
			  self complete: stages last.
			  stages last values ]
]

{ #category : 'initialization' }
DsJob >> setPool: aPool node: aNode output: anOutput [

	pool := aPool.
	node := aNode.
	output := anOutput.
	isCancelled := false.
	events := AtomicSharedQueue new.
	futures := IdentitySet new.
	bounds := IdentityDictionary new.
	stages := OrderedCollection new.
	stagesOfExchanges := IdentityDictionary new.
	self addStageFor: node output: output
]

{ #category : 'accessing' }
DsJob >> stages [

	^ stages
]

{ #category : 'accessing' }
DsJob >> stagesFor: anExchange [
	"Answer the stages that write what the exchange moves, one for each of its inputs."

	^ stagesOfExchanges at: anExchange
]

{ #category : 'accessing' }
DsJob >> startedAt [

	^ startedAt
]

{ #category : 'private' }
DsJob >> submit: index of: aStage [

	| piece task future |
	aStage program ifNil: [ aStage program: (pool programFor: (DsStageProgram branches: aStage branches output: aStage output)) ].
	piece := aStage pieces at: index.
	task := DsTask work: (DsStageTask
			         program: aStage program
			         branch: piece key
			         piece: piece value forTask
			         name: ('{1}-{2}' format: {
						          aStage number.
						          index })
			         directory: self directoryName).
	task program: aStage program.
	task timeLimit: pool taskTimeLimit.
	task lateness: [ :seconds | aStage isLate: seconds ].
	future := futures add: (pool submitTask: task).
	aStage taskStarted: index.
	future whenDone: [ :ended |
			events nextPut: {
					aStage.
					index.
					ended } ]
]

{ #category : 'operations' }
DsJob >> valuesFrom: start to: stop [
	"Answer the values of these tasks of the last stage. For who does not need all of them."

	stages last want: (start to: stop).
	self complete: stages last.
	^ (start to: stop) collect: [ :index | (stages last results at: index) value ]
]
