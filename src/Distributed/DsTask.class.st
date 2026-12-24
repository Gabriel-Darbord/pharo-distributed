"
I am a piece of work on its way through a DsPool: its bytes, the DsFuture for who waits, and the attempts to run it. More than one attempt may run at the same time; the first that ends well counts, and the others are told to stop.

	task := DsTask work: (DsCall function: #factorial arguments: #( 100 )).
	task timeLimit: 10 seconds.
	(pool submitTask: task) value
"
Class {
	#name : 'DsTask',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'future',
		'timeLimit',
		'program',
		'attempts',
		'losses',
		'label',
		'lateness',
		'workerNames',
		'placement',
		'waitingSince'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'instance creation' }
DsTask class >> work: anObject [
	"The object understands #runOn: with the DsWorker that runs it. It is turned into bytes now: what it holds may change afterwards, and what cannot be sent is refused here."

	^ self new
		  setBytes: (DsSerializer bytesOf: anObject) label: anObject label;
		  yourself
]

{ #category : 'attempts' }
DsTask >> addAttempt: anAttempt [

	workerNames := workerNames copyWith: anAttempt worker name.
	attempts add: anAttempt
]

{ #category : 'attempts' }
DsTask >> addLoss: aString [

	losses add: aString
]

{ #category : 'attempts' }
DsTask >> attempts [
	"The attempts that run now."

	^ attempts
]

{ #category : 'accessing' }
DsTask >> bytes [

	^ bytes
]

{ #category : 'accessing' }
DsTask >> future [

	^ future
]

{ #category : 'testing' }
DsTask >> isDone [

	^ future isDone
]

{ #category : 'placement' }
DsTask >> isNear: aWorker [
	"Whether no other worker has more reason to run me."

	^ placement isNil or: [ placement isNear: aWorker ]
]

{ #category : 'accessing' }
DsTask >> label [

	^ label
]

{ #category : 'attempts' }
DsTask >> lateness: aBlock [
	"The block gets the seconds an attempt has run and answers whether that is much more than one expects. An idle worker then runs me too. Only for a task that may run twice."

	lateness := aBlock
]

{ #category : 'attempts' }
DsTask >> losses [
	"What is known of each worker that was lost while it ran me."

	^ losses
]

{ #category : 'attempts' }
DsTask >> needsSecondAttempt [

	^ lateness isNotNil and: [
			  attempts size = 1 and: [
					  | attempt |
					  attempt := attempts first.
					  attempt isStopped not and: [ lateness value: attempt seconds ] ] ]
]

{ #category : 'accessing' }
DsTask >> placement: aPlacement [
	"The workers that have what I read."

	placement := aPlacement
]

{ #category : 'printing' }
DsTask >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: label;
		nextPut: $)
]

{ #category : 'accessing' }
DsTask >> program [

	^ program
]

{ #category : 'accessing' }
DsTask >> program: aProgram [
	"The object that a worker must have before it runs me, or nil."

	program := aProgram
]

{ #category : 'attempts' }
DsTask >> removeAttempt: anAttempt [

	attempts remove: anAttempt ifAbsent: [ ]
]

{ #category : 'accessing' }
DsTask >> secondsOfWaiting [

	^ Time millisecondClockValue - waitingSince / 1000.0
]

{ #category : 'initialization' }
DsTask >> setBytes: aByteArray label: aString [

	bytes := aByteArray.
	label := aString.
	future := DsFuture new.
	attempts := OrderedCollection new.
	losses := OrderedCollection new.
	workerNames := #(  ).
	waitingSince := Time millisecondClockValue
]

{ #category : 'accessing' }
DsTask >> timeLimit [

	^ timeLimit
]

{ #category : 'accessing' }
DsTask >> timeLimit: aDuration [
	"How long one attempt may run, or nil. The time in the queue does not count."

	timeLimit := aDuration
]

{ #category : 'placement' }
DsTask >> workerAmong: free of: all [
	"Answer the free worker that should run me, or nil when I wait for a busy one."

	^ placement
		  ifNil: [ free first ]
		  ifNotNil: [ (placement bestOf: free) ifNil: [ placement anyOf: free among: all after: self secondsOfWaiting ] ]
]

{ #category : 'attempts' }
DsTask >> workerNames [
	"The names of the workers that ran me, in the order they began."

	^ workerNames
]
