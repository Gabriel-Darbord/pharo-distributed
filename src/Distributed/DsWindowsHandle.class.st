"
I hold a handle of Windows, and close it once: when I am asked to, or when the object that owns me is garbage collected.

	handle := DsWindowsHandle on: anAddress owner: aProcess.
	handle isOpen. ""true""
	handle close

A handle means something in one process only. In an image that was saved and started again, such as the copy that a worker starts from, the same number may be the handle of something else. There I count as closed.
"
Class {
	#name : 'DsWindowsHandle',
	#superclass : 'Object',
	#instVars : [
		'address',
		'session'
	],
	#category : 'Distributed-System',
	#package : 'Distributed',
	#tag : 'System'
}

{ #category : 'instance creation' }
DsWindowsHandle class >> on: anExternalAddress owner: anObject [
	"I do not know the owner: it would never be collected."

	| handle |
	handle := self new
		          setAddress: anExternalAddress;
		          yourself.
	anObject finalizationRegistry add: anObject finalizer: handle.
	^ handle
]

{ #category : 'accessing' }
DsWindowsHandle >> address [

	^ address
]

{ #category : 'operations' }
DsWindowsHandle >> close [

	self isOpen ifTrue: [ DsWindowsLibrary uniqueInstance closeHandle: address ].
	address := nil
]

{ #category : 'finalization' }
DsWindowsHandle >> finalize [

	self close
]

{ #category : 'testing' }
DsWindowsHandle >> isOpen [

	^ address isNotNil and: [ session == Smalltalk session ]
]

{ #category : 'initialization' }
DsWindowsHandle >> setAddress: anExternalAddress [

	address := anExternalAddress.
	session := Smalltalk session
]
