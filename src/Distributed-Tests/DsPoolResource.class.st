"
I hold one pool of two workers for all the tests that do not harm it.

	DsPoolResource current pool

When the environment has DISTRIBUTED_TEST_PORT, one of the two workers is on another machine. `checks/machines` runs the tests so, with a container for each machine.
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

{ #category : 'private' }
DsPoolResource >> environmentAt: aString [

	^ OSEnvironment current at: aString ifAbsent: [ nil ]
]

{ #category : 'private' }
DsPoolResource >> joinPort [
	"The number of a port, when a worker of another machine takes part in the tests."

	^ (self environmentAt: 'DISTRIBUTED_TEST_PORT') ifNotNil: [ :text | text asInteger ]
]

{ #category : 'accessing' }
DsPoolResource >> pool [

	^ pool
]

{ #category : 'running' }
DsPoolResource >> setUp [

	super setUp.
	pool := DsPool new.
	pool memoryLimit: 512 * 1024 * 1024.
	self joinPort
		ifNil: [
				pool
					workerCount: 2;
					start ]
		ifNotNil: [ :port | self startWithAnotherMachineOn: port ]
]

{ #category : 'private' }
DsPoolResource >> startWithAnotherMachineOn: port [
	"One worker is here and one is on the other machine, so each exchange goes through the network. The pool writes outside of the directory for temporary files, which both share for the files that the tests make."

	pool
		workerCount: 1;
		storageIn: (self environmentAt: 'DISTRIBUTED_TEST_STORAGE');
		listenOn: '0.0.0.0' port: port secret: (self environmentAt: 'DISTRIBUTED_TEST_SECRET_FILE') asFileReference contents trim;
		start;
		waitForWorkers: 2 within: 2 minutes
]

{ #category : 'running' }
DsPoolResource >> tearDown [

	pool ifNotNil: [ pool stop ].
	super tearDown
]
