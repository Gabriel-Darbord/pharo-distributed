"
I am the output of the tasks that make one value of their elements. Without a zero, the first element is the first value. The task answers an array with the value, which is empty when there was neither a zero nor an element.
"
Class {
	#name : 'DsFold',
	#superclass : 'DsOutput',
	#instVars : [
		'zero',
		'adding',
		'hasZero'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsFold class >> block: aBlockOrSelector [
	"Begin with the first element."

	^ self new
		  setBlock: aBlockOrSelector distributedFunction;
		  yourself
]

{ #category : 'instance creation' }
DsFold class >> zero: anObject adding: aBlockOrSelector [

	^ self new
		  setZero: anObject adding: aBlockOrSelector distributedFunction;
		  yourself
]

{ #category : 'accessing' }
DsFold >> adding [

	^ adding
]

{ #category : 'testing' }
DsFold >> hasZero [

	^ hasZero
]

{ #category : 'accessing' }
DsFold >> label [

	^ 'make one value: ' , adding distributedLabel
]

{ #category : 'initialization' }
DsFold >> setBlock: aFunction [

	adding := aFunction.
	hasZero := false
]

{ #category : 'initialization' }
DsFold >> setZero: anObject adding: aFunction [

	zero := anObject.
	adding := aFunction.
	hasZero := true
]

{ #category : 'accessing' }
DsFold >> targetClass [

	^ DsFoldTarget
]

{ #category : 'accessing' }
DsFold >> zero [

	^ zero
]
