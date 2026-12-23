"
I handle, in a worker, an error that nobody handles in a process that a task started. An image without a display ends at such an error, and the pool would see a lost worker with no reason. I print the error in the log of the worker, end that process, and let the task fail with the error.

	(DsWorkerErrorHandler on: worker) install

I take the place of the ErrorHandler of the system and understand what it is asked.
"
Class {
	#name : 'DsWorkerErrorHandler',
	#superclass : 'Object',
	#instVars : [
		'worker'
	],
	#category : 'Distributed-Pool',
	#package : 'Distributed',
	#tag : 'Pool'
}

{ #category : 'instance creation' }
DsWorkerErrorHandler class >> on: aWorker [

	^ self new
		  setWorker: aWorker;
		  yourself
]

{ #category : 'handling' }
DsWorkerErrorHandler >> handleError: anException [

	DsWorker print: anException.
	worker process: Processor activeProcess failedWith: anException.
	Processor activeProcess terminate
]

{ #category : 'handling' }
DsWorkerErrorHandler >> handleError: anException log: shouldLog [

	self handleError: anException
]

{ #category : 'handling' }
DsWorkerErrorHandler >> handleNotification: aNotification [

	aNotification resume
]

{ #category : 'handling' }
DsWorkerErrorHandler >> handleWarning: aWarning [

	aWarning resume
]

{ #category : 'operations' }
DsWorkerErrorHandler >> install [
	"Pharo 13 has another message for it."

	(ErrorHandler respondsTo: #default:)
		ifTrue: [ ErrorHandler default: self ]
		ifFalse: [ ErrorHandler defaultErrorHandler: self ]
]

{ #category : 'handling' }
DsWorkerErrorHandler >> onPrimitiveError: aString [
	"The system itself is broken: end, and the pool sees a lost worker with this in its log."

	VTermOutputDriver stderr
		nextPutAll: aString;
		lf;
		flush.
	Smalltalk exitFailure
]

{ #category : 'initialization' }
DsWorkerErrorHandler >> setWorker: aWorker [

	worker := aWorker
]
