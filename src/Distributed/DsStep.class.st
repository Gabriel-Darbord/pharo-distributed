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

{ #category : 'testing' }
DsStep >> keepsKeys [
	"Whether a pair comes out with the key that it had, so that it is still in the partition of its key."

	^ false
]

{ #category : 'testing' }
DsStep >> keepsPlaces [
	"Whether the same elements come out in the same order each time that a partition is computed. A block that answers a collection may answer a Set, whose order is another one in another image."

	^ false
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

{ #category : 'testing' }
DsStep >> needsCut [
	"Whether I only work when all the pairs of a key are in one partition."

	^ false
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
