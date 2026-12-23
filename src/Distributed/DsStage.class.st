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
		'durations'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStage class >> node: aNode output: anOutput [
	"The tasks compute the elements of the node and give them to the output."

	^ self new
		  setBranches: aNode branches output: anOutput;
		  yourself
]

{ #category : 'accessing' }
DsStage >> branches [

	^ branches
]

{ #category : 'accessing' }
DsStage >> counters [
	"What my tasks did up to now."

	^ (results select: [ :each | each isNotNil ]) inject: DsCounters new into: [ :sum :each | sum + each counters ]
]

{ #category : 'accessing' }
DsStage >> exchanges [
	"Answer the exchanges I read from."

	^ (branches collect: [ :each | each leaf ] as: IdentitySet) select: [ :each | each isExchange ]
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

{ #category : 'accessing' }
DsStage >> losses [
	"How many results were lost after they had been made."

	^ losses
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

{ #category : 'operations' }
DsStage >> prepareIn: aJob [
	"Ask for the pieces: what I read is there. Again when something was lost, since the files are others then."

	pieces := OrderedCollection new.
	branches doWithIndex: [ :branch :index | (branch leaf piecesIn: aJob) do: [ :each | pieces add: index -> each ] ].
	results ifNil: [
			results := Array new: pieces size.
			startedAt := DateAndTime now ].
	wanted ifNil: [ wanted := 1 to: pieces size ]
]

{ #category : 'printing' }
DsStage >> printBranch: aBranch on: aStream [

	aStream
		tab;
		nextPutAll: aBranch leaf label;
		cr.
	aBranch steps do: [ :each |
			aStream
				tab;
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
			self printBranch: branch on: aStream ].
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

	program := aProgram
]

{ #category : 'accessing' }
DsStage >> resultAt: index put: aResult [

	inFlight remove: index ifAbsent: [ ].
	results at: index put: aResult.
	durations := durations copyWith: aResult counters milliseconds / 1000.0.
	self isComplete ifTrue: [ endedAt := DateAndTime now ]
]

{ #category : 'accessing' }
DsStage >> results [

	^ results
]

{ #category : 'initialization' }
DsStage >> setBranches: anArray output: anOutput [

	branches := anArray.
	output := anOutput.
	inFlight := Set new.
	durations := #(  ).
	losses := 0
]

{ #category : 'printing' }
DsStage >> taskCount [
	"How many tasks I have. Before what I read is there, a sort may still need fewer."

	^ pieces ifNil: [ branches inject: 0 into: [ :sum :each | sum + each leaf partitionCount ] ] ifNotNil: [ pieces size ]
]

{ #category : 'operations' }
DsStage >> taskEnded: index [
	"It ended without a result."

	inFlight remove: index ifAbsent: [ ]
]

{ #category : 'operations' }
DsStage >> taskStarted: index [

	inFlight add: index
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
