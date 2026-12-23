"
I hold one pool of two workers for all the tests that do not harm it.

	DsPoolResource current pool
"
Class {
	#name : 'DsPoolResource',
	#superclass : 'TestResource',
	#instVars : [
		'pool'
	],
	#category : 'Distributed-Tests-Pool',
	#package : 'Distributed-Tests',
	#tag : 'Pool'
}

{ #category : 'accessing' }
DsPoolResource >> pool [

	^ pool
]

{ #category : 'running' }
DsPoolResource >> setUp [

	super setUp.
	pool := DsPool new
		        workerCount: 2;
		        memoryLimit: 512 * 1024 * 1024;
		        start;
		        yourself
]

{ #category : 'running' }
DsPoolResource >> tearDown [

	pool ifNotNil: [ pool stop ].
	super tearDown
]
