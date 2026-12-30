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

	DsUndisturbed value: [
			self fail: (DsCancelled new
					 messageText: 'The task was cancelled';
					 yourself).
			pool ifNotNil: [ pool cancel: self ] ]
]

{ #category : 'private - ending' }
DsFuture >> end: aState with: anObject [
	"Answer whether this is the end of the task: a task ends once. Whoever ends it may be stopped meanwhile, for example by a time limit around #cancel. Those who wait must know the end all the same."

	^ DsUndisturbed value: [
			  (self takeEnd: aState with: anObject) ifNil: [ false ] ifNotNil: [ :waitingActions |
					  self wakeAll.
					  waitingActions do: [ :each | each value: self ].
					  true ] ]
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
	guard := DsLock new.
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

	^ self end: #received with: aByteArray
]

{ #category : 'private - ending' }
DsFuture >> takeEnd: aState with: anObject [
	"Answer the actions to evaluate, or nil when I have ended before."

	^ guard critical: [
			  self isDone ifFalse: [
					  | taken |
					  result := anObject.
					  state := aState.
					  taken := actions.
					  actions := #(  ).
					  taken ] ]
]

{ #category : 'evaluating' }
DsFuture >> value [
	"Wait for the task to end. Answer its value, or signal its error."

	self wait.
	^ self valueNow
]

{ #category : 'private' }
DsFuture >> valueNow [
	"Whoever comes first reads the bytes, and all get the same object. Two processes may read them at the same moment. Then the first one that has read them says what the value is: no message comes between the last comparison and the assignments. A process that is stopped while it reads has changed nothing."

	| bytes value |
	state = #failed ifTrue: [ ^ result copy signal ].
	state == #received ifFalse: [ ^ result ].
	bytes := result.
	value := DsSerializer objectFrom: bytes.
	state == #received ifTrue: [
			result := value.
			state := #read ].
	^ result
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
	"No process comes between the question and the wait."

	DsUserInterface isWaiting ifTrue: [ DsUserInterface liveUntil: [ self isDone ] ].
	[ state == #waiting ] whileTrue: [ done wait ].
	done signal
]

{ #category : 'waiting' }
DsFuture >> waitAtMost: aDuration [
	"Answer whether the task has ended."

	self isDone ifTrue: [ ^ true ].
	(done waitTimeoutMilliseconds: aDuration asMilliSeconds) ifFalse: [ done signal ].
	^ self isDone
]

{ #category : 'private - ending' }
DsFuture >> wakeAll [
	"One process that waits could wake the next, but it may be stopped before it does. The last signal is for a process that is about to wait."

	[ done isEmpty ] whileFalse: [ done signal ].
	done signal
]

{ #category : 'operations' }
DsFuture >> whenDone: aBlock [
	"Evaluate the block with me when the task ends, or now when it has ended. The pool runs it: the block must be short and must not wait."

	| hasEnded |
	hasEnded := guard critical: [
			            self isDone ifFalse: [ actions add: aBlock ].
			            self isDone ].
	hasEnded ifTrue: [ aBlock value: self ]
]
