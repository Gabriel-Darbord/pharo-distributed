"
I hand objects from some processes to one other, in their order.

	| queue |
	queue := DsQueue new.
	[ queue nextPut: 3 ] fork.
	queue next. ""waits: 3""

A process can be stopped at any moment while it puts something into me: I then have it, or I do not, and the others go on. The AtomicSharedQueue of Pharo does not promise that. When a process is stopped while it puts something there, the queue can stay cut in two parts, and nobody gets what comes later. It can also lose the signal for the process that waits, when something comes just as that process sees that there is nothing.

I have no lock, because each message of a pool goes through me, and a DsLock starts a process each time. What is new is a chain of associations, the newest first, each with the one before it as its value. A chain changes by one assignment. Pharo changes from one process to another only when a message is sent or a loop goes back, so nothing comes between the comparison with == and the assignment behind it.

Only one process takes from me. What it was just taking is lost when it is stopped.
"
Class {
	#name : 'DsQueue',
	#superclass : 'Object',
	#instVars : [
		'items',
		'available',
		'newest'
	],
	#category : 'Distributed-Processes',
	#package : 'Distributed',
	#tag : 'Processes'
}

{ #category : 'initialization' }
DsQueue >> initialize [

	super initialize.
	items := OrderedCollection new.
	available := Semaphore new
]

{ #category : 'testing' }
DsQueue >> isEmpty [

	^ newest isNil and: [ items isEmpty ]
]

{ #category : 'accessing' }
DsQueue >> next [
	"Wait until there is something, take the first of it and answer it. There can be more signals than objects, so I look again after each one."

	[ self takeNew isEmpty ] whileTrue: [ available wait ].
	^ items removeFirst
]

{ #category : 'accessing' }
DsQueue >> nextPut: anObject [
	"Nobody looks at what I have before the signal, so it must come, also when this process is stopped just before it. One signal too many does no harm."

	[
		[ self tryToPut: anObject ] whileFalse.
		available signal ] ifCurtailed: [ available signal ].
	^ anObject
]

{ #category : 'accessing' }
DsQueue >> takeAll [
	"Answer all that is there now, without waiting."

	| taken |
	taken := self takeNew.
	items := OrderedCollection new.
	^ taken
]

{ #category : 'private' }
DsQueue >> takeNew [
	"Answer all that nobody took yet, in its order."

	| link chain |
	newest ifNil: [ ^ items ].
	link := newest.
	newest := nil. "No message between the two"
	chain := OrderedCollection new.
	[ link isNil ] whileFalse: [
			chain addFirst: link key.
			link := link value ].
	items addAllLast: chain.
	^ items
]

{ #category : 'private' }
DsQueue >> tryToPut: anObject [
	"Answer false when another process put something at the same moment."

	| before link |
	before := newest.
	link := Association key: anObject value: before.
	newest == before ifFalse: [ ^ false ].
	newest := link. "No message since the comparison"
	^ true
]
