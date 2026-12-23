"
I am an object that many tasks need, such as the steps of a stage. A worker gets me once, before the first of these tasks, and forgets me when the pool says so.

	program := pool programFor: anObject.
	""In the task""
	worker programAt: program id.
	pool forgetProgram: program
"
Class {
	#name : 'DsProgram',
	#superclass : 'Object',
	#instVars : [
		'id',
		'bytes'
	],
	#category : 'Distributed-Tasks',
	#package : 'Distributed',
	#tag : 'Tasks'
}

{ #category : 'instance creation' }
DsProgram class >> id: anInteger object: anObject [

	^ self new
		  setId: anInteger bytes: (DsSerializer bytesOf: anObject);
		  yourself
]

{ #category : 'accessing' }
DsProgram >> bytes [

	^ bytes
]

{ #category : 'accessing' }
DsProgram >> id [

	^ id
]

{ #category : 'initialization' }
DsProgram >> setId: anInteger bytes: aByteArray [

	id := anInteger.
	bytes := aByteArray
]
