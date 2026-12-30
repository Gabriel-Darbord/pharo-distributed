"
I stand for the pool of a future, and remember which futures I was told to cancel.

	pool := DsCancelledFutures new.
	future setPool: pool.
	future cancel.
	pool waitFor: future. """"true""""
"
Class {
	#name : 'DsCancelledFutures',
	#superclass : 'Object',
	#instVars : [
		'futures',
		'arrived'
	],
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'operations' }
DsCancelledFutures >> cancel: aFuture [

	futures add: aFuture.
	arrived signal
]

{ #category : 'initialization' }
DsCancelledFutures >> initialize [

	super initialize.
	futures := OrderedCollection new.
	arrived := Semaphore new
]

{ #category : 'testing' }
DsCancelledFutures >> waitFor: aFuture [
	"Answer whether it is cancelled within some seconds."

	arrived waitTimeoutSeconds: 5.
	^ futures includes: aFuture
]
