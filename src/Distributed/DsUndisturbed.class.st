"
I evaluate one block to its end, in a process of its own, while the process that asked waits.

	DsUndisturbed value: [ connection send: bytes ]

A time limit such as #valueWithin:onTimeout:, and #terminate, can stop a process at any moment, also in the middle of a change. A time limit can even fall into the block of an #ensure:, and the rest of that block is then not evaluated. Nobody else knows my process, so nobody stops it: they stop the process that waits, and my block goes on to its end. So a change that I make is made as a whole or not at all.

- The process that waits gets the value of the block, or its error.
- When the active process is already mine, a block is evaluated at once, as a part of the first one.
- The block cannot return from its method with ^, because the method does not run in my process.
- The process that waits can be gone before the block ends. So the block itself remembers what it opens.

The priority of my process is one above that of the process that waits. So my block most often ends before anything else runs.

Nobody can stop a block that I evaluate, so it must not be one of the user, nor one that may never end. Such a block stays in its own process, and I only evaluate what must follow:

	DsUndisturbed evaluate: [ job run ] thenAlways: [ job close ]
"
Class {
	#name : 'DsUndisturbed',
	#superclass : 'Object',
	#instVars : [
		'work',
		'result',
		'failure',
		'ended',
		'hasEnded',
		'isAbandoned',
		'process'
	],
	#classVars : [
		'Current'
	],
	#category : 'Distributed-Processes',
	#package : 'Distributed',
	#tag : 'Processes'
}

{ #category : 'accessing' }
DsUndisturbed class >> current [
	"The one whose process is active, or nil. Nobody can stop the active process when there is one."

	^ Current valueOrNil
]

{ #category : 'evaluating' }
DsUndisturbed class >> evaluate: aBlock thenAlways: endBlock [
	"Evaluate the first block here, then the second one, undisturbed. Answer the value of the first one.
	This is more than #ensure:, where a time limit can stop the second block too, or come just before it. The process that evaluates the second block is there from the beginning. It looks each second whether my method is still running, for the case that nobody could tell it."

	| caller method left end |
	caller := Processor activeProcess.
	method := thisContext.
	left := Semaphore new.
	end := self on: [
			       [ (left waitTimeoutMilliseconds: 1000) and: [ method isDead not and: [ caller isTerminated not ] ] ] whileTrue.
			       endBlock value ].
	end start.
	^ [
		  | value |
		  value := aBlock value.
		  left signal.
		  end waitForValue.
		  value ] ifCurtailed: [
			  left signal.
			  end waitForEnd ]
]

{ #category : 'class initialization' }
DsUndisturbed class >> initialize [

	Current := ProcessLocalVariable new
]

{ #category : 'instance creation' }
DsUndisturbed class >> on: aBlock [

	^ self new
		  setWork: aBlock;
		  yourself
]

{ #category : 'evaluating' }
DsUndisturbed class >> value: aBlock [
	"Evaluate the block to its end, whatever happens to the active process. Answer its value, or signal its error."

	self current ifNotNil: [ ^ aBlock value ].
	^ (self on: aBlock)
		  start;
		  waitForValue
]

{ #category : 'evaluating' }
DsUndisturbed >> evaluate [
	"My process runs this. The process that waits signals the error again."

	Current value: self.
	result := work
		          on: Error
		          do: [ :error |
				          failure := error.
				          nil ].
	hasEnded := true.
	ended signal
]

{ #category : 'testing' }
DsUndisturbed >> isAbandoned [
	"Whether the process that waited for my value was stopped. A block that has not changed anything yet need not begin then."

	^ isAbandoned
]

{ #category : 'initialization' }
DsUndisturbed >> setWork: aBlock [

	work := aBlock.
	isAbandoned := false.
	hasEnded := false.
	ended := Semaphore new
]

{ #category : 'evaluating' }
DsUndisturbed >> start [

	process := [ self evaluate ]
		           forkAt: (Processor activePriority + 1 min: Processor highestPriority)
		           named: 'Distributed: undisturbed'
]

{ #category : 'waiting' }
DsUndisturbed >> waitForEnd [
	"Only one process waits, and it can come back when it was stopped here. No other process comes between the question and the wait. My process most often ends before that. If not, look each second whether it is still there: who ends all the processes of an image, as SUnit does after a test, ends mine too."

	[ hasEnded ] whileFalse: [
			((ended waitTimeoutMilliseconds: 1000) and: [ process isTerminated and: [ hasEnded not ] ]) ifTrue: [
					failure := DsError new messageText: 'The process of a block that must end was ended'.
					hasEnded := true ] ]
]

{ #category : 'waiting' }
DsUndisturbed >> waitForValue [

	[ self waitForEnd ] ifCurtailed: [ isAbandoned := true ].
	failure ifNotNil: [ failure signal ].
	^ result
]
