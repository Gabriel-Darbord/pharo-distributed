"
I am a future with a fault, to show that a search finds it. I end without the lock. When a process ends me while it interrupts another one that does the same, both believe that they did it, and those who wait for me can see different ends.
"
Class {
	#name : 'DsUnlockedFuture',
	#superclass : 'DsFuture',
	#category : 'Distributed-Interleavings-Tests',
	#package : 'Distributed-Interleavings-Tests'
}

{ #category : 'private - ending' }
DsUnlockedFuture >> takeEnd: aState with: anObject [
	"Like DsFuture, without guard critical:."

	| taken |
	self isDone ifTrue: [ ^ nil ].
	result := anObject.
	state := aState.
	taken := actions.
	actions := #(  ).
	^ taken
]
