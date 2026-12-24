"
I am the command that makes an image a worker of a pool on another machine:

	pharo --headless my.image distributed-worker --host the.pool.machine --port 7077 --secret-file secret.txt

The secret is in a file because every user of a machine can read the arguments of its processes. The image must have this library and the code of the tasks.
"
Class {
	#name : 'DsWorkerCommand',
	#superclass : 'ClapPharoApplication',
	#category : 'Distributed-Machines',
	#package : 'Distributed',
	#tag : 'Machines'
}

{ #category : 'command line' }
DsWorkerCommand class >> commandSpecification [

	<commandline>
	^ (ClapCommandSpec id: DsWorker commandName asSymbol)
		  description: 'Work for a DsPool, until it ends';
		  commandClass: self;
		  addHelp;
		  addFlagWithPositional: #host description: 'the machine of the pool';
		  addFlagWithPositional: #port description: 'the port where the pool waits for workers';
		  addFlagWithPositional: #'secret-file' description: 'a file with the secret of the pool';
		  addFlagWithPositional: #storage
		  description: 'the directory for what the tasks write; that of the system for temporary files when absent';
		  addFlagWithPositional: #'data-port'
		  description: 'the port where the other workers read what this one wrote; a free one when absent';
		  addFlag: #unprotected
		  description: 'encrypt nothing, for a pool that was told so: who is on the network can read all, and run code here';
		  addFlagWithPositional: #configuration description: 'for the pool itself: a file with all of this, which is removed';
		  yourself
]

{ #category : 'execution' }
DsWorkerCommand >> execute [
	"Pharo 13 knows exitFailure: only of the context."

	[ self work ]
		on: DsError , NetworkError , FileException
		do: [ :error | ^ self context exitFailure: error messageText asString ].
	self exitSuccess
]

{ #category : 'private' }
DsWorkerCommand >> option: aSymbol [

	^ self option: aSymbol ifAbsent: [ DsError signal: 'The option --' , aSymbol , ' is missing' ]
]

{ #category : 'private' }
DsWorkerCommand >> option: aSymbol ifAbsent: aBlock [

	^ (self hasFlag: aSymbol)
		  ifTrue: [ (self positional: aSymbol) value asString ]
		  ifFalse: aBlock
]

{ #category : 'private' }
DsWorkerCommand >> work [

	(self hasFlag: #configuration) ifTrue: [ ^ DsWorker startFromFile: (self option: #configuration) asFileReference ].
	DsWorker
		join: (self option: #host)
		port: (self option: #port) asInteger
		secret: (self option: #'secret-file') asFileReference contents trimBoth
		in: (self option: #storage ifAbsent: [ FileLocator temp fullName ]) asFileReference
		dataPort: (self option: #'data-port' ifAbsent: [ '0' ]) asInteger
		encrypts: (self hasFlag: #unprotected) not
]
