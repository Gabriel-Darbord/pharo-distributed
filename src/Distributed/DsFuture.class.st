"
I am the value of a task that a worker computes, before it is there.

	future := pool submit: [ 1000 factorial printString size ].
	future isDone.
	future value.	""waits""
	future valueWithin: 5 seconds.
	future cancel

When the task failed, #value signals its error: a DsRemoteError for an error of the task itself, and a DsTimeLimitExceeded, DsCancelled or DsWorkersLost for the others. #error answers it without signaling.

The object is read from its bytes by the first process that asks for it, and not by the processes of the pool.
"
Class {
	#name : 'DsFuture',
	#superclass : 'Object',
	#instVars : [
		'pool',
		'state',
		'result',
		'done',
		'guard',
		'actions'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'operations' }
DsFuture >> cancel [
	"Stop the task when it still runs. Who waits for its value gets a DsCancelled."

	self fail: (DsCancelled new
			 messageText: 'The task was cancelled';
			 yourself).
	pool ifNotNil: [ pool cancel: self ]
]

{ #category : 'private - ending' }
DsFuture >> end: aState with: anObject [

	guard critical: [
			self isDone ifTrue: [ ^ false ].
			result := anObject.
			state := aState ].
	done signal.
	actions do: [ :each | each value: self ].
	actions := #(  ).
	^ true
]

{ #category : 'error handling' }
DsFuture >> error [
	"Wait for the task to end. Answer its error, or nil when it ended well."

	self wait.
	^ state = #failed ifTrue: [ result ]
]

{ #category : 'private - ending' }
DsFuture >> fail: anError [

	^ self end: #failed with: anError
]

{ #category : 'testing' }
DsFuture >> hasFailed [

	^ state = #failed
]

{ #category : 'initialization' }
DsFuture >> initialize [

	super initialize.
	state := #waiting.
	done := Semaphore new.
	guard := Mutex new.
	actions := OrderedCollection new
]

{ #category : 'testing' }
DsFuture >> isDone [
	"Whether the task has ended, well or not."

	^ state ~= #waiting
]

{ #category : 'printing' }
DsFuture >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: state;
		nextPut: $)
]

{ #category : 'initialization' }
DsFuture >> setPool: aPool [

	pool := aPool
]

{ #category : 'private - ending' }
DsFuture >> succeedWithBytes: aByteArray [
	"Answer whether this is the end of the task: a task ends once."

	^ self end: #received with: aByteArray
]

{ #category : 'evaluating' }
DsFuture >> value [
	"Wait for the task to end. Answer its value, or signal its error."

	self wait.
	^ self valueNow
]

{ #category : 'private' }
DsFuture >> valueNow [

	state = #failed ifTrue: [ ^ result copy signal ].
	^ guard critical: [
			  state = #received ifTrue: [
					  result := DsSerializer objectFrom: result.
					  state := #read ].
			  result ]
]

{ #category : 'accessing' }
DsFuture >> valueWithin: aDuration [
	"As #value, but signal DsTimeLimitExceeded when the task has not ended by then. The task goes on: #cancel stops it."

	(self waitAtMost: aDuration) ifFalse: [
		DsTimeLimitExceeded signal: 'The task has not ended within ' , aDuration humanReadablePrintString ].
	^ self valueNow
]

{ #category : 'waiting' }
DsFuture >> wait [

	DsUserInterface isWaiting ifTrue: [ DsUserInterface liveUntil: [ self isDone ] ].
	done wait.
	done signal
]

{ #category : 'waiting' }
DsFuture >> waitAtMost: aDuration [
	"Answer whether the task has ended."

	(done waitTimeoutMilliseconds: aDuration asMilliSeconds) ifTrue: [ ^ false ].
	done signal.
	^ true
]

{ #category : 'operations' }
DsFuture >> whenDone: aBlock [
	"Evaluate the block with me when the task ends, or now when it has ended. The pool runs it: the block must be short and must not wait."

	guard critical: [
			self isDone ifFalse: [
					actions add: aBlock.
					^ self ] ].
	aBlock value: self
]
