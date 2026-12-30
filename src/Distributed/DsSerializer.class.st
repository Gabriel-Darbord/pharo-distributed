"
I turn an object and all it holds into bytes for another image, and refuse with a DsNotSendable what has a meaning only in this one: a running process, a lock, an open file, a socket, memory outside of the image, a pool.

	DsSerializer objectFrom: (DsSerializer bytesOf: { [ :each | each + 1 ]. 41 })

Blocks go through DsBlockCheck. Fuel writes the objects, except arrays of simple records, which DsRecordWriter writes much faster.
"
Class {
	#name : 'DsSerializer',
	#superclass : 'Object',
	#instVars : [
		'verdicts'
	],
	#classVars : [
		'Refused'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'converting' }
DsSerializer class >> bytesOf: anObject [

	^ self new bytesOf: anObject
]

{ #category : 'private' }
DsSerializer class >> fuelObjectFrom: aByteArray [
	"Fuel warns that a block of a Playground is in no method of this image, which is right and no matter."

	^ FLMaterializer new
		  disableMethodChangedWarning;
		  onStream: aByteArray readStream;
		  materializeRoot
]

{ #category : 'converting' }
DsSerializer class >> objectFrom: aByteArray [

	^ aByteArray first = 0
		  ifTrue: [ self fuelObjectFrom: aByteArray allButFirst ]
		  ifFalse: [ DsRecordReader recordsFrom: aByteArray allButFirst ]
]

{ #category : 'accessing' }
DsSerializer class >> refused [
	"The classes whose objects stay in their image, by name because not all exist in every version of Pharo, and what to call such an object. I remember them when all are there: another process may ask meanwhile, and this one may be stopped."

	^ Refused ifNil: [
			  | all |
			  all := IdentityDictionary new.
			  {
				  (#Context -> 'a stack that runs in this image').
				  (#Process -> 'a process of this image').
				  (#Semaphore -> 'a semaphore, which processes of this image wait for').
				  (#Mutex -> 'a lock of this image').
				  (#Monitor -> 'a lock of this image').
				  (#Delay -> 'a delay of this image').
				  (#Socket -> 'a socket this image has open').
				  (#File -> 'a file this image has open. Send its reference').
				  (#AbstractBinaryFileStream -> 'a file this image has open. Send its reference').
				  (#StdioStream -> 'a stream of the process of this image').
				  (#ExternalObject -> 'memory outside of the image').
				  (#ExternalAddress -> 'memory outside of the image').
				  (#FFIExternalReference -> 'memory outside of the image').
				  (#DsLock -> 'a lock of this image').
				  (#DsPool -> 'a pool of workers').
				  (#DsFuture -> 'the result of a task that this image waits for. Send its value') } do: [ :each |
				  Smalltalk globals at: each key ifPresent: [ :class | all at: class put: each value ] ].
			  Refused := all ]
]

{ #category : 'accessing' }
DsSerializer class >> reset [

	<script>
	Refused := nil
]

{ #category : 'converting' }
DsSerializer >> bytesOf: anObject [
	"The first byte says who reads the others: Fuel, or DsRecordReader."

	^ anObject class == Array
		  ifTrue: [ #[ 1 ] , (DsRecordWriter bytesOf: anObject serializedWith: [ :objects | self fuelBytesOf: objects ]) ]
		  ifFalse: [ #[ 0 ] , (self fuelBytesOf: anObject) ]
]

{ #category : 'private' }
DsSerializer >> fuelBytesOf: anObject [

	| stream snapshot |
	stream := DsByteStream on: (ByteArray new: 1000).
	snapshot := DsBlockSnapshot new.
	FLSerializer new
		environment: (DsGlobals on: self class environment);
		when: [ :object | self isReplaced: object ] substituteBy: [ :aBlock | snapshot copyOf: aBlock ];
		object: anObject;
		onStream: stream;
		serialize.
	^ stream contents
]

{ #category : 'initialization' }
DsSerializer >> initialize [

	super initialize.
	verdicts := IdentityDictionary new
]

{ #category : 'private' }
DsSerializer >> isReplaced: anObject [
	"Answer whether the object is a block, which must be checked. Signal an error when the object must not leave."

	| verdict |
	verdict := verdicts at: anObject class ifAbsentPut: [ self verdictFor: anObject ].
	verdict == #free ifTrue: [ ^ false ].
	verdict == #block ifTrue: [ ^ true ].
	DsNotSendable signal: (String streamContents: [ :stream |
				 stream
					 print: anObject class;
					 nextPutAll: ' cannot be sent: it is ';
					 nextPutAll: verdict ])
]

{ #category : 'private' }
DsSerializer >> verdictFor: anObject [

	(anObject isKindOf: BlockClosure) ifTrue: [ ^ #block ].
	self class refused keysAndValuesDo: [ :class :reason | (anObject isKindOf: class) ifTrue: [ ^ reason ] ].
	^ #free
]
