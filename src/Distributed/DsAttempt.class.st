"
I am one run of a DsTask by one worker. My number goes with the task to the worker and comes back with its answer, so that the answer of an attempt nobody waits for any more is recognised and dropped.
"
Class {
	#name : 'DsAttempt',
	#superclass : 'Object',
	#instVars : [
		'id',
		'task',
		'worker',
		'startedAt',
		'stoppedAt'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'instance creation' }
DsAttempt class >> id: anInteger task: aTask worker: aWorker [

	^ self new
		  setId: anInteger task: aTask worker: aWorker;
		  yourself
]

{ #category : 'time' }
DsAttempt >> forgive: seconds [
	"The image of the pool did nothing for that long, or the whole machine: the task is not to blame."

	startedAt := startedAt + (seconds * 1000000) truncated.
	stoppedAt ifNotNil: [ stoppedAt := stoppedAt + (seconds * 1000000) truncated ]
]

{ #category : 'accessing' }
DsAttempt >> id [

	^ id
]

{ #category : 'stopping' }
DsAttempt >> isStopped [
	"Whether the worker was told to stop me."

	^ stoppedAt isNotNil
]

{ #category : 'time' }
DsAttempt >> isTooLong [

	^ task timeLimit isNotNil and: [ self seconds > task timeLimit asSeconds ]
]

{ #category : 'time' }
DsAttempt >> seconds [
	"How long I have been running."

	^ Time microsecondClockValue - startedAt / 1000000.0
]

{ #category : 'stopping' }
DsAttempt >> secondsSinceStop [

	^ Time microsecondClockValue - stoppedAt / 1000000.0
]

{ #category : 'initialization' }
DsAttempt >> setId: anInteger task: aTask worker: aWorker [

	id := anInteger.
	task := aTask.
	worker := aWorker.
	startedAt := Time microsecondClockValue
]

{ #category : 'stopping' }
DsAttempt >> stop [

	self isStopped ifTrue: [ ^ self ].
	stoppedAt := Time microsecondClockValue.
	worker send: #cancel id: id
]

{ #category : 'accessing' }
DsAttempt >> task [

	^ task
]

{ #category : 'accessing' }
DsAttempt >> worker [

	^ worker
]
