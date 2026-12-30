"
I let one process in at a time, as a Mutex does, and I still do so when processes are stopped at any moment. The process that is in can enter again.

	| lock |
	lock := DsLock new.
	lock critical: [ 3 + 4 ]

A Mutex does not withstand a time limit. A wait that #valueWithin:onTimeout: stops gives back a turn that it never had, and from then on two processes can be in. When the time limit falls into the end of #critical:, the turn is never given back, and everybody waits for ever.

So the process that sends #critical: never holds my Mutex itself. A DsUndisturbed holds it and evaluates the block, and nobody can stop that one.

- A process that is stopped while it waits for its turn changes nothing: its block is not evaluated.
- A process that is stopped while its block runs leaves at once, and the block goes on to its end. So a block never leaves a change half made.

The block follows the rules of DsUndisturbed: it is short, and it does not return from its method with ^.
"
Class {
	#name : 'DsLock',
	#superclass : 'Object',
	#instVars : [
		'mutex'
	],
	#category : 'Distributed-Processes',
	#package : 'Distributed',
	#tag : 'Processes'
}

{ #category : 'mutual exclusion' }
DsLock >> critical: aBlock [
	"Evaluate the block while no other process is in. Answer its value, or signal its error."

	DsUndisturbed current ifNotNil: [ ^ mutex critical: aBlock ].
	^ DsUndisturbed value: [ mutex critical: [ DsUndisturbed current isAbandoned ifFalse: [ aBlock value ] ] ]
]

{ #category : 'initialization' }
DsLock >> initialize [

	super initialize.
	mutex := Mutex new
]
