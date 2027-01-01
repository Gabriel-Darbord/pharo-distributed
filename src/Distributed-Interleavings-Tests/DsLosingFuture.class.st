"
I am a future with a fault, to show that a search finds it. I ask whether the task has ended before I take the lock, and not inside of it. When the task ends between the two, nobody evaluates the action.
"
Class {
	#name : 'DsLosingFuture',
	#superclass : 'DsFuture',
	#category : 'Distributed-Interleavings-Tests',
	#package : 'Distributed-Interleavings-Tests'
}

{ #category : 'operations' }
DsLosingFuture >> whenDone: aBlock [
	"The end can come between the question and the lock."

	self isDone ifTrue: [ ^ aBlock value: self ].
	guard critical: [ actions := actions copyWith: aBlock ]
]
