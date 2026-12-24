"
I copy a block, with the values that the variables around it have now. A block does not hold the values of the variables that its method assigns: it shares these variables with the method. My copy shares nothing, so it does the same for ever, whatever the method assigns later.

	factor := 1.
	copy := DsBlockSnapshot new copyOf: [ :each | each * factor ].
	factor := 2.
	copy value: 10.	""10""

The compiler puts the variables that a block shares with its method in an array, and the block holds the array. I make a new array, with only the variables that the block reads: the others may hold much that nobody needs, or something that cannot be sent. A variable that a Playground made, because nobody declared it, is a literal of the code. Then I copy the code too, unless the block is sent at once: with `copiesCode: false`.

A block that is in a variable is copied in the same way. Any other object is not copied: when it changes, my copy sees it.

I also say whether two copies do the same.

"
Class {
	#name : 'DsBlockSnapshot',
	#superclass : 'Object',
	#instVars : [
		'copies',
		'compared',
		'copiesCode'
	],
	#category : 'Distributed-Sending',
	#package : 'Distributed',
	#tag : 'Sending'
}

{ #category : 'private - code' }
DsBlockSnapshot >> codeOf: aBlock [
	"Answer a copy of its code, where the variables that a Playground made keep the value that they have now. It is in a copy of the code around it, because the source of a block is found through its place there."

	| code |
	code := self copyCode: aBlock compiledBlock.
	self put: code atThePlaceOf: aBlock compiledBlock.
	^ code
]

{ #category : 'accessing' }
DsBlockSnapshot >> copiesCode: aBoolean [
	"Whether I keep the values of the variables that a Playground made. Sending a block takes them in any case."

	copiesCode := aBoolean
]

{ #category : 'private - code' }
DsBlockSnapshot >> copyCode: aCompiledBlock [

	| copy |
	copy := aCompiledBlock copy.
	aCompiledBlock literals doWithIndex: [ :each :index |
			(self isOfAPlayground: each) ifTrue: [
				copy literalAt: index put: (WorkspaceVariable key: each name value: (self valueOf: each value)) ].
			(self innerCodeIn: each) ifNotNil: [ :code | self put: (self copyCode: code) in: copy at: index ] ].
	^ copy
]

{ #category : 'copying' }
DsBlockSnapshot >> copyOf: aBlock [
	"A block may call itself, through a variable that holds it. So its copy is known before its variables are copied, and a copy is its own copy."

	| copy readsLiterals |
	copies at: aBlock ifPresent: [ :known | ^ known ].
	readsLiterals := copiesCode and: [ self sharesLiterals: aBlock compiledBlock ].
	(readsLiterals or: [ aBlock numCopiedValues > 0 or: [ aBlock outerContext isNotNil ] ]) ifFalse: [ ^ aBlock ].
	copy := self looseCopyOf: aBlock.
	copies
		at: aBlock put: copy;
		at: copy put: copy.
	self copyVariablesOf: aBlock to: copy.
	readsLiterals ifTrue: [ copy compiledBlock: (self codeOf: aBlock) ].
	^ copy
]

{ #category : 'private' }
DsBlockSnapshot >> copyVariablesOf: aBlock to: aCopy [

	| shared |
	aBlock numCopiedValues = 0 ifTrue: [ ^ self ].
	shared := self sharedVariablesOf: aBlock.
	1 to: aBlock numCopiedValues do: [ :position |
			| value |
			value := aBlock at: position.
			aCopy at: position put: (shared
					 at: position
					 ifPresent: [ :indexes |
							 | values |
							 values := Array new: value size.
							 indexes do: [ :index | values at: index put: (self valueOf: (value at: index)) ].
							 values ]
					 ifAbsent: [ self valueOf: value ]) ]
]

{ #category : 'comparing' }
DsBlockSnapshot >> does: aBlock theSameAs: anotherBlock [
	"Whether two copies surely do the same: they are from the same place in the code, and their variables hold the same objects, or blocks that do the same."

	| shared |
	(aBlock == anotherBlock or: [ (compared at: aBlock ifAbsent: [ nil ]) == anotherBlock ]) ifTrue: [ ^ true ].
	aBlock compiledBlock == anotherBlock compiledBlock ifFalse: [ ^ false ].
	aBlock numCopiedValues = 0 ifTrue: [ ^ true ].
	compared at: aBlock put: anotherBlock.
	shared := self sharedVariablesOf: aBlock.
	^ (1 to: aBlock numCopiedValues) allSatisfy: [ :position |
			  | value other |
			  value := aBlock at: position.
			  other := anotherBlock at: position.
			  shared
				  at: position
				  ifPresent: [ :indexes | indexes allSatisfy: [ :index | self is: (value at: index) theSameAs: (other at: index) ] ]
				  ifAbsent: [ self is: value theSameAs: other ] ]
]

{ #category : 'private' }
DsBlockSnapshot >> holdsBlock: aValue [
	"Not with #isBlock: a file reference understands it as a question about the file, and fails when there is none."

	^ aValue isKindOf: BlockClosure
]

{ #category : 'initialization' }
DsBlockSnapshot >> initialize [

	super initialize.
	copies := IdentityDictionary new.
	compared := IdentityDictionary new.
	copiesCode := true
]

{ #category : 'private - code' }
DsBlockSnapshot >> innerCodeIn: aLiteral [
	"Answer the code of the block that this literal is, or nil. A block that needs nothing from outside is there itself, and not only its code."

	(self holdsBlock: aLiteral) ifTrue: [ ^ aLiteral compiledBlock ].
	(aLiteral isKindOf: CompiledBlock) ifTrue: [ ^ aLiteral ].
	^ nil
]

{ #category : 'comparing' }
DsBlockSnapshot >> is: aValue theSameAs: anotherValue [

	aValue == anotherValue ifTrue: [ ^ true ].
	^ (self holdsBlock: aValue) and: [ (self holdsBlock: anotherValue) and: [ self does: aValue theSameAs: anotherValue ] ]
]

{ #category : 'private - code' }
DsBlockSnapshot >> isOfAPlayground: aLiteral [

	^ (aLiteral isKindOf: WorkspaceVariable) or: [ aLiteral isKindOf: AdditionalBinding ]
]

{ #category : 'private' }
DsBlockSnapshot >> looseCopyOf: aBlock [
	"Without what ties it to the method that made it. A block that needs nothing from outside has none of that."

	^ aBlock outerContext ifNil: [ aBlock copy ] ifNotNil: [
			  aBlock copy
				  outerContext: nil;
				  receiver: nil;
				  yourself ]
]

{ #category : 'private - code' }
DsBlockSnapshot >> put: aCopy atThePlaceOf: aCompiledCode [

	| outer outerCopy |
	aCompiledCode isCompiledMethod ifTrue: [ ^ self ].
	outer := aCompiledCode outerCode.
	outerCopy := outer copy.
	outer literals doWithIndex: [ :each :index |
		(self innerCodeIn: each) == aCompiledCode ifTrue: [ self put: aCopy in: outerCopy at: index ] ].
	self put: outerCopy atThePlaceOf: outer
]

{ #category : 'private - code' }
DsBlockSnapshot >> put: innerCode in: aCompiledCode at: index [

	| literal |
	innerCode outerCode: aCompiledCode.
	literal := aCompiledCode literalAt: index.
	aCompiledCode literalAt: index put: ((self holdsBlock: literal)
			 ifTrue: [
					 literal copy
						 compiledBlock: innerCode;
						 yourself ]
			 ifFalse: [ innerCode ])
]

{ #category : 'private' }
DsBlockSnapshot >> sharedVariablesOf: aBlock [
	"The block holds values, one after the other, and arrays of the variables that it shares. Answer the positions of these arrays, each with the indexes of the variables in it that the block reads."

	| node positions shared |
	node := DsBlockCheck sourceNodeOf: aBlock.
	positions := Dictionary new.
	node scope copiedVars do: [ :each |
			(each isStoringTempVector and: [ each originalVar scope ~~ node scope ]) ifTrue: [
				positions at: each name put: each index - aBlock numArgs ] ].
	shared := Dictionary new.
	positions do: [ :position | shared at: position put: Set new ].
	positions ifNotEmpty: [
			node variableNodes do: [ :each |
					| variable |
					variable := each variable.
					(variable isLocalVariable and: [ variable isTempVectorTemp ]) ifTrue: [
						positions at: variable vectorName ifPresent: [ :position | (shared at: position) add: variable index ] ] ] ].
	^ shared
]

{ #category : 'private - code' }
DsBlockSnapshot >> sharesLiterals: aCompiledCode [
	"Whether it reads variables that a Playground made."

	^ aCompiledCode literals anySatisfy: [ :each |
		  (self isOfAPlayground: each) or: [ (self innerCodeIn: each) ifNil: [ false ] ifNotNil: [ :code | self sharesLiterals: code ] ] ]
]

{ #category : 'private' }
DsBlockSnapshot >> valueOf: aValue [

	^ (self holdsBlock: aValue)
		  ifTrue: [ self copyOf: aValue ]
		  ifFalse: [ aValue ]
]
