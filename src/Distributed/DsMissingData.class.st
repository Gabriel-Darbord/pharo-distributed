"
I tell that a file which a task wrote for others cannot be read any more. The job runs that task again, and then the one that wanted to read. The user sees me only when that happens again and again.

	DsMissingData new storage: 'a storage' path: 'a file'; signal
"
Class {
	#name : 'DsMissingData',
	#superclass : 'DsError',
	#instVars : [
		'storage',
		'path'
	],
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}

{ #category : 'accessing' }
DsMissingData >> distributedDetails [

	^ {
		  #missingData.
		  storage.
		  path }
]

{ #category : 'accessing' }
DsMissingData >> storage: aStorage path: aPath [

	storage := aStorage.
	path := aPath.
	self messageText: ('The file {1} of the storage {2}, which another task wrote, cannot be read' format: {
				 path.
				 storage })
]
