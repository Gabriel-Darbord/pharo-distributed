"
I say where a task finds what it reads, so that it goes there: how many bytes are in the memory of which worker, and in the files of which storage. A task that finds no free place among them can wait a moment, and then goes elsewhere: each worker can read what another one keeps.
"
Class {
	#name : 'DsPlacement',
	#superclass : 'Object',
	#instVars : [
		'workers',
		'storages'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'adding' }
DsPlacement >> addStorage: aStorage bytes: anInteger [

	storages at: aStorage put: (storages at: aStorage ifAbsent: [ 0 ]) + anInteger + 1
]

{ #category : 'adding' }
DsPlacement >> addWorker: aWorker bytes: anInteger [
	"The worker has them in memory."

	workers at: aWorker put: (workers at: aWorker ifAbsent: [ 0 ]) + anInteger + 1
]

{ #category : 'choosing' }
DsPlacement >> anyOf: free among: all after: seconds [
	"The task has waited that long, and none of its places is free. Answer another worker, one that had nothing to do for some time, or nil. When its places are gone there is nothing to wait for."

	(all anySatisfy: [ :each | (self bytesNear: each) > 0 ]) ifFalse: [ ^ free first ].
	^ seconds < self patience ifFalse: [ free detect: [ :each | each secondsIdle >= self patience ] ifNone: [ nil ] ]
]

{ #category : 'choosing' }
DsPlacement >> bestOf: free [
	"Answer the worker with the most of what the task reads, or nil when none of them has any."

	| best |
	self isAnywhere ifTrue: [ ^ free first ].
	best := free detectMax: [ :each | self bytesNear: each ].
	^ (self bytesNear: best) > 0 ifTrue: [ best ]
]

{ #category : 'private' }
DsPlacement >> bytesNear: aWorker [
	"Memory counts more than a file."

	^ (workers at: aWorker ifAbsent: [ 0 ]) * 2 + (storages at: aWorker storage ifAbsent: [ 0 ])
]

{ #category : 'initialization' }
DsPlacement >> initialize [

	super initialize.
	workers := IdentityDictionary new.
	storages := Dictionary new
]

{ #category : 'testing' }
DsPlacement >> isAnywhere [
	"Whether no place is better than another."

	^ workers isEmpty and: [ storages isEmpty ]
]

{ #category : 'testing' }
DsPlacement >> isNear: aWorker [

	^ self isAnywhere or: [ (self bytesNear: aWorker) > 0 ]
]

{ #category : 'accessing' }
DsPlacement >> patience [
	"How many seconds a task waits for a worker that is near its data. To read from the memory of another worker costs little beside a worker that does nothing."

	^ 1
]
