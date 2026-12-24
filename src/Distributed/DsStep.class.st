"
I am one operation that each partition does alone. My subclasses say what I do with an element.

The steps that follow each other run together: each one gives what it makes to the next one, and no collection is built between them. I answer the block that takes an element and gives what comes of it to the next block:

	step := DsCollectStep selector: #collect: block: [ :each | each * 2 ].
	(step into: [ :each | Transcript show: each printString; cr ] in: nil) value: 21
"
Class {
	#name : 'DsStep',
	#superclass : 'Object',
	#instVars : [
		'block',
		'selector'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'testing' }
DsStep class >> isAbstract [

	^ self == DsStep
]

{ #category : 'instance creation' }
DsStep class >> selector: aSymbol block: aBlockOrSelector [
	"The selector is the message that made me, which the plan shows. A block that cannot be sent is refused here, where the stack still tells who wrote it."

	^ self new
		  setSelector: aSymbol block: aBlockOrSelector distributedFunction;
		  yourself
]

{ #category : 'operations' }
DsStep >> into: aBlock in: aRun [
	"Answer a block that takes an element and gives what comes of it to aBlock."

	^ self subclassResponsibility
]

{ #category : 'keeping' }
DsStep >> keptPieceIn: aRun [
	"Answer what my worker keeps of the elements that come out of me, or nil."

	^ nil
]

{ #category : 'accessing' }
DsStep >> label [

	^ String streamContents: [ :stream |
			  stream
				  nextPutAll: selector;
				  space;
				  nextPutAll: block distributedLabel ]
]

{ #category : 'printing' }
DsStep >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: self label;
		nextPut: $)
]

{ #category : 'initialization' }
DsStep >> setSelector: aSymbol block: aFunction [

	selector := aSymbol.
	block := aFunction
]
