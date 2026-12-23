"
I handle, in a worker, an error that nobody handles in a process that a task started. An image without a display ends at such an error, and the pool would see a lost worker with no reason. I print the error in the log of the worker, end that process, and let the task fail with the error.

	ErrorHandler default: (DsWorkerErrorHandler on: worker)
"
Class {
	#name : 'DsWorkerErrorHandler',
	#superclass : 'NonInteractiveErrorHandler',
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
DsWorkerErrorHandler >> handleError: anException log: shouldLog [

	DsWorker print: anException.
	worker process: Processor activeProcess failedWith: anException.
	Processor activeProcess terminate
]

{ #category : 'initialization' }
DsWorkerErrorHandler >> setWorker: aWorker [

	worker := aWorker
]
