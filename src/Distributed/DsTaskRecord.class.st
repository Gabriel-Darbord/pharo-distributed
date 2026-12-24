"
I am what a DsStage remembers of one of its tasks, to look at: its piece, the workers that ran it, and what it did. I hold neither the piece nor the result.

	pool jobs last stages first slowestTask seconds
"
Class {
	#name : 'DsTaskRecord',
	#superclass : 'Object',
	#instVars : [
		'stage',
		'index',
		'label',
		'isFromKept',
		'task',
		'workerNames',
		'counters',
		'state'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsTaskRecord class >> stage: aNumber index: anInteger piece: aTaskPiece task: aTask [

	^ self new
		  setStage: aNumber
		  index: anInteger
		  piece: aTaskPiece
		  task: aTask;
		  yourself
]

{ #category : 'accessing' }
DsTaskRecord >> counters [
	"What the task did, or nil when it has not ended well."

	^ counters
]

{ #category : 'accessing' }
DsTaskRecord >> end: aStateName [
	"The task is over. Forget it: it holds its piece."

	state = 'running' ifFalse: [ ^ self ].
	state := aStateName.
	workerNames := task workerNames.
	task := nil
]

{ #category : 'accessing' }
DsTaskRecord >> endWith: aCounters [

	counters := aCounters.
	self end: 'done'
]

{ #category : 'accessing' }
DsTaskRecord >> index [

	^ index
]

{ #category : 'testing' }
DsTaskRecord >> isFromKept [
	"Whether the task began from a partition that was kept."

	^ isFromKept
]

{ #category : 'accessing' }
DsTaskRecord >> label [
	"What the piece of the task is."

	^ label
]

{ #category : 'accessing' }
DsTaskRecord >> name [

	^ '{1}-{2}' format: {
			  stage.
			  index }
]

{ #category : 'printing' }
DsTaskRecord >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: self name;
		nextPutAll: ', ';
		nextPutAll: state;
		nextPut: $)
]

{ #category : 'accessing' }
DsTaskRecord >> seconds [
	"How long the task ran in its worker, or nil."

	^ counters ifNotNil: [ counters milliseconds / 1000.0 ]
]

{ #category : 'initialization' }
DsTaskRecord >> setStage: aNumber index: anInteger piece: aTaskPiece task: aTask [

	stage := aNumber.
	index := anInteger.
	label := aTaskPiece label.
	isFromKept := aTaskPiece isKept.
	task := aTask.
	state := 'running'
]

{ #category : 'accessing' }
DsTaskRecord >> state [
	"'waiting' when no worker has it yet, 'running', 'done', 'failed' or 'stopped'."

	^ (state = 'running' and: [ self workerNames isEmpty ])
		  ifTrue: [ 'waiting' ]
		  ifFalse: [ state ]
]

{ #category : 'accessing' }
DsTaskRecord >> workerNames [
	"The workers that ran the task, in the order they began. There are several when one was lost or late."

	| current |
	current := task.
	^ current ifNil: [ workerNames ] ifNotNil: [ current workerNames ]
]
