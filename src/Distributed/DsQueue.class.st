"
I hand objects from some processes to one other, in their order.

	| queue |
	queue := DsQueue new.
	[ queue nextPut: 3 ] fork.
	queue next. ""waits: 3""

A process can be stopped at any moment while it puts something into me: I then have it, or I do not, and the others go on. The AtomicSharedQueue of Pharo does not promise that. When a process is stopped while it puts something there, the queue can stay cut in two parts, and nobody gets what comes later. It can also lose the signal for the process that waits, when something comes just as that process sees that there is nothing.
"
Class {
	#name : 'DsQueue',
	#superclass : 'Object',
	#instVars : [
		'items',
		'lock',
		'available'
	],
	#category : 'Distributed-Processes',
	#package : 'Distributed',
	#tag : 'Processes'
}

{ #category : 'initialization' }
DsQueue >> initialize [

	super initialize.
	items := OrderedCollection new.
	lock := DsLock new.
	available := Semaphore new
]

{ #category : 'testing' }
DsQueue >> isEmpty [

	^ items isEmpty
]

{ #category : 'accessing' }
DsQueue >> next [
	"Wait until there is something, take the first of it and answer it. There can be more signals than objects, so I look again after each one."

	| taken |
	[
		taken := lock critical: [ items ifEmpty: [ #(  ) ] ifNotEmpty: [ { items removeFirst } ] ].
		taken isEmpty ] whileTrue: [ available wait ].
	^ taken first
]

{ #category : 'accessing' }
DsQueue >> nextPut: anObject [

	lock critical: [
			items addLast: anObject.
			available signal ].
	^ anObject
]

{ #category : 'accessing' }
DsQueue >> takeAll [
	"Answer all that is there now, without waiting."

	^ lock critical: [
			  | taken |
			  taken := items.
			  items := OrderedCollection new.
			  taken ]
]
