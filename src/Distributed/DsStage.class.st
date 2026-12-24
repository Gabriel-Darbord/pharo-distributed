"
I am a set of tasks that do the same on different pieces, and need nothing from each other. A plan is cut in stages at its exchanges: a stage reads sources or what earlier stages wrote, and writes for a later one, or for the image that asks.

I know which results are there. When the file that holds one of them is lost, the result is missing again and its task runs again.
"
Class {
	#name : 'DsStage',
	#superclass : 'Object',
	#instVars : [
		'number',
		'branches',
		'output',
		'pieces',
		'wanted',
		'results',
		'program',
		'startedAt',
		'endedAt',
		'losses',
		'inFlight',
		'durations',
		'records',
		'label',
		'taskCount',
		'state',
		'node',
		'misses',
		'isDeep',
		'programs'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStage class >> node: aNode output: anOutput [
	"The tasks compute the elements of the node and give them to the output."

	^ self new
		  setNode: aNode output: anOutput;
		  yourself
]

{ #category : 'inspector' }
DsStage class >> tableOf: aBlock for: aJob builder: aBuilder [
	"Answer a table of the tasks that the block answers, the slowest first."

	^ DsUserInterface
		  tableOf: [ aBlock value sort: [ :one :other | (one seconds ifNil: [ 0 ]) >= (other seconds ifNil: [ 0 ]) ] ]
		  columns: {
				  {
					  'Task'.
					  [ :task | task name ] }.
				  {
					  'State'.
					  [ :task | task state ] }.
				  (DsJobReport seconds: [ :task | task seconds ] titled: 'Time').
				  {
					  'Worker'.
					  [ :task | ' then ' join: task workerNames ] }.
				  {
					  'Rows in'.
					  [ :task | task counters ifNotNil: [ :counters | counters rowsRead ] ] }.
				  {
					  'Rows out'.
					  [ :task | task counters ifNotNil: [ :counters | counters rowsWritten ] ] }.
				  (DsJobReport bytes: [ :task | task counters ifNotNil: [ :counters | counters memory ] ] titled: 'Memory').
				  {
					  'Piece'.
					  [ :task | task label ] } }
		  for: aJob
		  builder: aBuilder
]

{ #category : 'accessing' }
DsStage >> branches [

	^ branches
]

{ #category : 'changing' }
DsStage >> close [
	"The job is over. Keep what tells of it, and let go of the data: a pool remembers its last jobs."

	taskCount := self taskCount.
	state := self isComplete
		         ifTrue: [ 'done' ]
		         ifFalse: [ startedAt ifNil: [ 'not run' ] ifNotNil: [ 'stopped' ] ].
	(startedAt isNotNil and: [ endedAt isNil ]) ifTrue: [ endedAt := DateAndTime now ].
	records do: [ :each | each end: 'stopped' ].
	branches := #(  ).
	programs := #(  ).
	pieces := output := program := node := nil.
	results ifNotNil: [ results do: [ :each | each ifNotNil: [ each forgetValue ] ] ]
]

{ #category : 'accessing' }
DsStage >> counters [
	"What my tasks did up to now."

	^ self tasks inject: DsCounters new into: [ :sum :each | each counters ifNil: [ sum ] ifNotNil: [ :counters | sum + counters ] ]
]

{ #category : 'accessing' }
DsStage >> doneCount [
	"How many results are there."

	^ results ifNil: [ 0 ] ifNotNil: [ results count: [ :each | each isNotNil ] ]
]

{ #category : 'private' }
DsStage >> endedTasks [

	^ self tasks select: [ :each | each counters isNotNil ]
]

{ #category : 'accessing' }
DsStage >> exchanges [
	"Answer the exchanges I read from, each once, in the order of the branches."

	^ (branches flatCollect: [ :each | each exchanges ] as: OrderedCollection)
		  removeDuplicates;
		  yourself
]

{ #category : 'operations' }
DsStage >> forget: aStorage path: aPathOrNil [
	"The file is lost, or all that was in the storage. The results that were there are missing again."

	results ifNil: [ ^ self ].
	results doWithIndex: [ :each :index |
			(each isNotNil and: [ each value storage = aStorage and: [ aPathOrNil isNil or: [ each value path = aPathOrNil ] ] ]) ifTrue: [
					results at: index put: nil.
					losses := losses + 1 ] ]
]

{ #category : 'operations' }
DsStage >> forgetPieces [
	"Some of what I read was lost and will be in other files."

	pieces := nil
]

{ #category : 'testing' }
DsStage >> hasLostTooMuch [
	"Results that are lost again and again have a reason that running once more does not remove."

	^ losses > (results size * 5)
]

{ #category : 'initialization' }
DsStage >> initialize [

	super initialize.
	inFlight := Set new.
	records := OrderedDictionary new.
	durations := #(  ).
	losses := 0.
	misses := Dictionary new.
	isDeep := false.
	programs := OrderedCollection new
]

{ #category : 'inspector' }
DsStage >> inspectionTasks: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Tasks'>
	^ self class tableOf: [ self tasks asArray ] for: nil builder: aBuilder
]

{ #category : 'testing' }
DsStage >> isComplete [

	^ pieces isNotNil and: [ wanted allSatisfy: [ :each | (results at: each) isNotNil ] ]
]

{ #category : 'testing' }
DsStage >> isLate: seconds [
	"A task is late when half of the others have ended and it takes three times as long as the middle one of them. The pool asks from a process of its own: nothing here changes what I hold."

	| ended |
	ended := durations.
	(seconds > 2 and: [ ended isNotEmpty and: [ ended size * 2 >= wanted size ] ]) ifFalse: [ ^ false ].
	^ seconds > (3 * (ended sorted at: ended size + 1 // 2))
]

{ #category : 'testing' }
DsStage >> isPrepared [

	^ pieces isNotNil
]

{ #category : 'testing' }
DsStage >> isSkewed [
	"Whether one task read many more rows than the others. With few rows that costs nothing."

	| skew |
	skew := self skew.
	^ skew isLarge and: [ skew largest >= 1000 ]
]

{ #category : 'accessing' }
DsStage >> keptCount [
	"How many of my tasks began from a partition that was kept."

	^ self tasks count: [ :each | each isFromKept ]
]

{ #category : 'accessing' }
DsStage >> label [
	"What I read."

	^ label
]

{ #category : 'accessing' }
DsStage >> largestTask [
	"The one that read the most rows, or nil before one has ended."

	^ self endedTasks ifNotEmpty: [ :ended | ended detectMax: [ :each | each counters rowsRead ] ] ifEmpty: [ nil ]
]

{ #category : 'accessing' }
DsStage >> losses [
	"How many results were lost after they had been made."

	^ losses
]

{ #category : 'accessing' }
DsStage >> middleSeconds [
	"How long the task in the middle ran, when they stand in the order of their time."

	| seconds |
	seconds := (self tasks collect: [ :each | each seconds ]) select: [ :each | each isNotNil ].
	^ seconds ifNotEmpty: [ seconds sorted at: seconds size + 1 // 2 ] ifEmpty: [ nil ]
]

{ #category : 'losses' }
DsStage >> missed: index [
	"What the task should have begun from is not kept any more. When that happens again and again, the memory is too small for what several jobs keep: then I read nothing that is kept."

	misses at: index put: (misses at: index ifAbsent: [ 0 ]) + 1.
	(misses at: index) > 2 ifTrue: [ isDeep := true ].
	self readBranches.
	pieces := nil.
	program := nil
]

{ #category : 'accessing' }
DsStage >> missing [
	"Answer the indexes of the wanted pieces that have no result and that no task computes."

	^ wanted select: [ :each | (results at: each) isNil and: [ (inFlight includes: each) not ] ]
]

{ #category : 'accessing' }
DsStage >> number [

	^ number
]

{ #category : 'accessing' }
DsStage >> number: anInteger [

	number := anInteger
]

{ #category : 'accessing' }
DsStage >> output [

	^ output
]

{ #category : 'accessing' }
DsStage >> pieces [

	^ pieces
]

{ #category : 'planning' }
DsStage >> prepareIn: aJob [
	"Ask for the pieces: what I read is there. Again when something was lost, since the files are others then. A sort compares elements to make its pieces, so the block of the user may fail here: then I hold no pieces."

	| found |
	found := OrderedCollection new.
	branches doWithIndex: [ :branch :branchNumber |
			(branch positionsAndPiecesIn: aJob) do: [ :each |
					found add: (DsStagePiece
							 branch: branch
							 number: branchNumber
							 position: each key
							 piece: each value) ] ].
	self tellKeptOf: found.
	results ifNil: [
			results := Array new: found size.
			startedAt := DateAndTime now ].
	wanted ifNil: [ wanted := 1 to: found size ].
	pieces := found
]

{ #category : 'printing' }
DsStage >> printBranch: aBranch depth: anInteger on: aStream [
	"What the same task does to get the elements of the leaf stands after it, one tab further."

	aStream
		tab: anInteger;
		nextPutAll: aBranch leaf label;
		cr.
	aBranch leaf nestedBranches do: [ :each | self printBranch: each depth: anInteger + 1 on: aStream ].
	aBranch steps do: [ :each |
			aStream
				tab: anInteger;
				nextPutAll: each label;
				cr ]
]

{ #category : 'printing' }
DsStage >> printCountOf: anInteger named: aString on: aStream [

	aStream
		print: anInteger;
		space;
		nextPutAll: aString.
	anInteger = 1 ifFalse: [ aStream nextPut: $s ]
]

{ #category : 'printing' }
DsStage >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: number;
		nextPutAll: ', ';
		nextPutAll: self state;
		nextPutAll: ', ';
		print: self doneCount;
		nextPutAll: ' of ';
		print: self taskCount;
		nextPutAll: ' tasks)'
]

{ #category : 'printing' }
DsStage >> printPlanOn: aStream in: aJob [

	aStream
		nextPutAll: 'Stage ';
		print: number;
		nextPutAll: ', '.
	self printCountOf: self taskCount named: 'task' on: aStream.
	self exchanges ifNotEmpty: [ :exchanges |
			| before |
			before := ((exchanges asArray flatCollect: [ :each | aJob stagesFor: each ]) collect: [ :each | each number ]) sorted.
			aStream nextPutAll: (before size = 1
					 ifTrue: [ ', after stage ' ]
					 ifFalse: [ ', after stages ' ]).
			before do: [ :each | aStream print: each ] separatedBy: [ aStream nextPutAll: ' and ' ] ].
	aStream cr.
	branches doWithIndex: [ :branch :index |
			branches size > 1 ifTrue: [
					aStream
						tab;
						nextPutAll: 'part ';
						print: index;
						nextPut: $:;
						cr ].
			self printBranch: branch depth: 1 on: aStream ].
	aStream
		tab;
		nextPutAll: output label;
		cr
]

{ #category : 'accessing' }
DsStage >> program [

	^ program
]

{ #category : 'accessing' }
DsStage >> program: aProgram [

	program := aProgram.
	programs add: aProgram
]

{ #category : 'accessing' }
DsStage >> programs [
	"The workers got one more each time that something was not kept any more."

	^ programs
]

{ #category : 'accessing' }
DsStage >> progress [
	"From 0 to 1. The tasks that nobody wants do not count."

	| count |
	self state = 'done' ifTrue: [ ^ 1 ].
	count := wanted ifNil: [ self taskCount ] ifNotNil: [ wanted size ].
	^ count = 0
		  ifTrue: [ 0 ]
		  ifFalse: [ self doneCount / count min: 1 ]
]

{ #category : 'planning' }
DsStage >> readBranches [
	"What is kept changes the branches. The pieces stay the same ones, in the same order."

	branches := node branchesIgnoringKept: isDeep.
	label := ', ' join: (branches collect: [ :each | each leaf label ])
]

{ #category : 'accessing' }
DsStage >> resultAt: index put: aResult [

	(records at: index) endWith: aResult counters.
	inFlight remove: index ifAbsent: [ ].
	results at: index put: aResult.
	durations := durations copyWith: aResult counters milliseconds / 1000.0.
	self isComplete ifTrue: [ endedAt := DateAndTime now ]
]

{ #category : 'accessing' }
DsStage >> results [

	^ results
]

{ #category : 'accessing' }
DsStage >> seconds [
	"How long I ran, up to now when I still do, or nil."

	^ startedAt ifNotNil: [ ((endedAt ifNil: [ DateAndTime now ]) - startedAt) asMilliSeconds / 1000.0 ]
]

{ #category : 'initialization' }
DsStage >> setNode: aNode output: anOutput [

	node := aNode.
	output := anOutput.
	self readBranches
]

{ #category : 'accessing' }
DsStage >> skew [
	"How the task that read the most rows compares with the others."

	^ DsSkew of: (self endedTasks collect: [ :each | each counters rowsRead ])
]

{ #category : 'accessing' }
DsStage >> slowestTask [
	"The one that ran for the longest time, or nil before one has ended."

	^ self endedTasks ifNotEmpty: [ :ended | ended detectMax: [ :each | each seconds ] ] ifEmpty: [ nil ]
]

{ #category : 'accessing' }
DsStage >> state [
	"'waiting', 'running' or 'done'. When the job has ended: 'done', 'stopped' or 'not run'."

	state ifNotNil: [ ^ state ].
	startedAt ifNil: [ ^ 'waiting' ].
	^ self isComplete
		  ifTrue: [ 'done' ]
		  ifFalse: [ 'running' ]
]

{ #category : 'changing' }
DsStage >> task: aTask startedAt: index piece: aTaskPiece [

	records at: index put: (DsTaskRecord
			 stage: number
			 index: index
			 piece: aTaskPiece
			 task: aTask).
	inFlight add: index
]

{ #category : 'accessing' }
DsStage >> taskCount [
	"How many tasks I have. Before what I read is there, a sort may still need fewer."

	taskCount ifNotNil: [ ^ taskCount ].
	^ pieces ifNil: [ branches inject: 0 into: [ :sum :each | sum + each leaf partitionCount ] ] ifNotNil: [ pieces size ]
]

{ #category : 'operations' }
DsStage >> taskEnded: index [
	"It ended without a result."

	(records at: index) end: 'failed'.
	inFlight remove: index ifAbsent: [ ]
]

{ #category : 'accessing' }
DsStage >> tasks [
	"What is known of each task that was given to the pool, in the order of the pieces."

	^ records values sort: [ :one :other | one index <= other index ]
]

{ #category : 'planning' }
DsStage >> tellKeptOf: stagePieces [
	"A collection that is kept learns here which partitions it has."

	| indexes |
	indexes := IdentityDictionary new.
	stagePieces do: [ :each |
		each keepPointsAndIndexesDo: [ :point :index | (indexes at: point kept ifAbsentPut: [ OrderedCollection new ]) add: index ] ].
	indexes keysAndValuesDo: [ :kept :all | kept expect: all asSet asArray sorted ]
]

{ #category : 'accessing' }
DsStage >> values [

	^ results collect: [ :each | each value ]
]

{ #category : 'accessing' }
DsStage >> want: anInterval [
	"Only the tasks of these pieces need run."

	wanted := anInterval
]
